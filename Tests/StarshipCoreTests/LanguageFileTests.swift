import CZstd
@testable import StarshipCore
import XCTest

/// `LanguageFile` reads texts from an archive laid out as FM's `languages.fmf`, here a made-up one written for the test:
/// made-up languages, keys and texts, none of FM's.
final class LanguageFileTests: XCTestCase {
    private var folder: URL!

    override func setUp() {
        super.setUp()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("LanguageFileTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
        super.tearDown()
    }

    private static func le<T: FixedWidthInteger>(_ value: T) -> [UInt8] { withUnsafeBytes(of: value.littleEndian) { Array($0) } }
    private static func text(_ string: String) -> [UInt8] { le(UInt32(string.utf8.count)) + Array(string.utf8) }

    private static func compress(_ bytes: [UInt8]) -> [UInt8] {
        var output = [UInt8](repeating: 0, count: ZSTD_compressBound(bytes.count))
        let written = ZSTD_compress(&output, output.count, bytes, bytes.count, 3)
        precondition(ZSTD_isError(written) == 0)
        return Array(output[..<written])
    }

    /// A language's table: its signature, where its index is, its name, its texts, then the index. `filler` adds texts
    /// that don't compress, to make the table span many reads.
    static func table(_ texts: [(key: UInt32, forms: [String])], filler: Int = 0, index: Int? = nil) -> [UInt8] {
        var body = text("Made-up") + le(UInt32(1001))
        var offsets: [(UInt32, Int)] = []
        var state: UInt32 = 0x2545_F491
        for number in 0..<filler {
            offsets.append((0x2000_0000 + UInt32(number), 16 + body.count - 8))
            let noise = (0..<4096).map { _ -> UInt8 in
                state ^= state << 13; state ^= state >> 17; state ^= state << 5
                return 0x61 + UInt8(state % 26)
            }
            body += [1] + le(UInt32(noise.count)) + noise
        }
        for entry in texts {
            offsets.append((entry.key, 16 + body.count - 8))
            body += [UInt8(entry.forms.count)] + entry.forms.flatMap { text($0) }
        }
        let start = 16 + body.count
        body += le(UInt32(offsets.count)) + offsets.flatMap { le($0.0) + le(UInt32($0.1)) } + [0, 0, 0, 0]
        return [3, 1] + Array("ctl.".utf8) + le(UInt16(0x10)) + le(UInt32((index ?? start) - 8)) + le(UInt32(0)) + body
    }

    /// An archive holding `files`, compressed, as FM's .fmf files are laid out, and its path.
    func archive(_ files: [(name: String, bytes: [UInt8])], compressed: Bool = true) throws -> String {
        var data: [UInt8] = [], entries: [UInt8] = []
        for file in files {
            let stored = compressed ? Self.compress(file.bytes) : file.bytes
            let (name, ext) = (file.name.split(separator: ".").first.map(String.init) ?? "", "." + (file.name.split(separator: ".").last ?? ""))
            entries += Self.text(name) + Self.text(ext) + Self.le(UInt64(data.count)) + Self.le(UInt64(stored.count))
                + Self.le(UInt64(file.bytes.count)) + Self.le(UInt64(0)) + Self.le(UInt64(0))
            data += stored
        }
        let contents = Self.text("languages") + Self.le(UInt32(files.count)) + entries + Self.le(UInt32(0))
        let end = 26 + data.count
        let header = [2, 1] + Array("fmf.".utf8) + [0, 0, 0] + Self.le(UInt64(end - 9)) + [UInt8](repeating: 0, count: 9)
        let trailer = [0, 0] + Array("fmf.".utf8) + [0, 0, 0]
        let path = folder.appendingPathComponent("languages.fmf").path
        try Data(header + data + trailer + Self.compress(contents)).write(to: URL(fileURLWithPath: path))
        return path
    }

    private func why<T>(_ result: Result<T, LanguageFile.NotRead>) -> String? {
        if case .failure(let notRead) = result { return notRead.description }
        return nil
    }

    func testTheFormsOfEachTextAsked() throws {
        let path = try archive([
            ("made-up-a.ltc", Self.table([(0x1000_0001, ["Uno"]), (0x1000_0002, ["Dos[%male#1-hidden]", "Dós[%female#1-hidden]"])])),
            ("made-up-b.ltc", Self.table([(0x1000_0001, ["Ein"]), (0x1000_0002, ["Zwei"]), (0x1000_0003, ["Drei"])])),
        ])
        let forms = try LanguageFile.forms(archive: path, language: "made-up-a", keys: [0x1000_0002, 0x1000_0001]).get()
        XCTAssertEqual(forms.mapValues { $0.map { String(decoding: $0, as: UTF8.self) } },
                       [0x1000_0001: ["Uno"], 0x1000_0002: ["Dos[%male#1-hidden]", "Dós[%female#1-hidden]"]])
        XCTAssertEqual(try LanguageFile.forms(archive: path, language: "made-up-b", keys: [0x1000_0003]).get()[0x1000_0003], [Array("Drei".utf8)])
    }

    func testATableSpanningManyReads() throws {
        let path = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"]), (0x1000_0002, ["Dos"])], filler: 1200))])
        let forms = try LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0002, 0x1000_0001]).get()
        XCTAssertEqual(forms[0x1000_0001], [Array("Uno".utf8)])
        XCTAssertEqual(forms[0x1000_0002], [Array("Dos".utf8)])
    }

    func testAStoredTable() throws {
        let path = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"])]))], compressed: false)
        XCTAssertNotNil(why(LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0001])),
                        "FM's tables are compressed, so one that isn't isn't read")
    }

    func testNotReadWithoutTheLanguageOrTheText() throws {
        let path = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"])]))])
        XCTAssertEqual(why(LanguageFile.forms(archive: path, language: "other", keys: [0x1000_0001])),
                       "FM's language file has no table for the game's language")
        XCTAssertEqual(why(LanguageFile.forms(archive: path, language: "made-up", keys: [0x1000_0001, 0x1000_0009])),
                       "FM's table for the game's language has no text 0x10000009")
        XCTAssertEqual(why(LanguageFile.forms(archive: folder.appendingPathComponent("none.fmf").path, language: "made-up", keys: [1])),
                       "FM's language file isn't where FM keeps it")
    }

    func testNotReadWhenItIsntLaidOutAsFMs() throws {
        let path = folder.appendingPathComponent("languages.fmf").path
        try Data(repeating: 7, count: 4096).write(to: URL(fileURLWithPath: path))
        XCTAssertEqual(why(LanguageFile.read(archive: path, language: "made-up", keys: [1])),
                       "FM's language file isn't laid out as FM Starship reads it")

        let broken = "FM's table for the game's language isn't laid out as FM Starship reads it"
        var table = Self.table([(0x1000_0001, ["Uno"])])
        table[0] = 9
        _ = try archive([("made-up.ltc", table)])
        XCTAssertEqual(why(LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0001])), broken, "its signature")
        _ = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"])], index: 1 << 30))])
        XCTAssertEqual(why(LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0001])), broken, "an index past its end")
        _ = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"])], index: 30))])
        XCTAssertNotNil(why(LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0001])), "an index in its texts")
        _ = try archive([("made-up.ltc", Self.table([(0x1000_0001, [String(repeating: "x", count: 20_000)])]))])
        XCTAssertEqual(why(LanguageFile.read(archive: path, language: "made-up", keys: [0x1000_0001])), broken, "a text too long to be one of these")
    }

    func testFormsMustBeWholeAndUTF8() {
        XCTAssertEqual(LanguageFile.parse([2] + Self.text("a") + Self.text("bc") + [9, 9]), [Array("a".utf8), Array("bc".utf8)])
        XCTAssertNil(LanguageFile.parse([2] + Self.text("a")), "a form missing")
        XCTAssertNil(LanguageFile.parse([1] + Self.le(UInt32(2)) + [0xff, 0xfe]), "not UTF-8")
        XCTAssertNil(LanguageFile.parse([0]), "no forms")
        XCTAssertNil(LanguageFile.parse([]))
    }

    func testWhatsReadIsKeptUntilTheFileChanges() throws {
        let path = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Uno"])]))])
        XCTAssertEqual(try LanguageFile.forms(archive: path, language: "made-up", keys: [0x1000_0001]).get()[0x1000_0001], [Array("Uno".utf8)])
        _ = try archive([("made-up.ltc", Self.table([(0x1000_0001, ["Una vez más"])]))])
        XCTAssertEqual(try LanguageFile.forms(archive: path, language: "made-up", keys: [0x1000_0001]).get()[0x1000_0001],
                       [Array("Una vez más".utf8)], "a changed file is read again")
    }


    // The engine's part, through `StaffAttributeText`, with the word function's code and the archive made up.

    /// A table with a text for each band of `StaffAttributeTextTests.madeUp`, in the set FM's Mac build asks for, and the
    /// same texts in another set, which mustn't be read. `forms` gives a band's forms where it isn't plain.
    private func wordArchive(_ forms: [Int: [String]] = [:]) throws -> String {
        var entries: [(key: UInt32, forms: [String])] = []
        for (band, text) in StaffAttributeTextTests.madeUp.map(\.text).enumerated() {
            entries.append((MacLayout.Translations.ourPlatform << 28 | text, forms[band] ?? ["Band \(band)"]))
            entries.append((2 << 28 | text, ["Not ours"]))
        }
        return try archive([("made-up.ltc", Self.table(entries))])
    }

    private static let madeUpCode = StaffAttributeTextTests.code(StaffAttributeTextTests.madeUp)

    func testTheWordForEachValueFromTheFunctionsBandsAndTheTable() throws {
        let path = try wordArchive([0: ["Top[%male#1-hidden]", "Topp[%female#1-hidden]"]])
        let words = try StaffAttributeText.words(code: Self.madeUpCode, language: "made-up", archive: path, userFolder: nil).get()
        let bands = [7, 7, 7, 6, 6, 6, 5, 5, 5, 4, 4, 3, 3, 3, 2, 2, 2, 1, 1]
        XCTAssertEqual(words.men, bands.map { "Band \($0)" } + ["Top"], "1 to 3 in the last band, 20 in the first")
        XCTAssertEqual(words.women, bands.map { "Band \($0)" } + ["Topp"])
    }

    func testNoWordsUnlessTheFunctionHasFMsBands() throws {
        let path = try wordArchive()
        let other = StaffAttributeTextTests.code([(19, 0x5_0101)] + StaffAttributeTextTests.madeUp.dropFirst())
        XCTAssertEqual(why(StaffAttributeText.words(code: other, language: "made-up", archive: path, userFolder: nil)),
                       "FM's function for the word isn't laid out as FM Starship reads it")
        XCTAssertEqual(why(StaffAttributeText.words(code: [], language: "made-up", archive: path, userFolder: nil)),
                       "FM's function for the word isn't laid out as FM Starship reads it")
    }

    func testNoWordsWhenOneIsntCertain() throws {
        let path = try wordArchive([3: ["Doce", "Docena"]])
        XCTAssertEqual(why(StaffAttributeText.words(code: Self.madeUpCode, language: "made-up", archive: path, userFolder: nil)),
                       "FM's word for 12 in made-up isn't certain for a man and a woman")
    }

    func testNoWordsWhenFMMightReadALooseLanguageFile() throws {
        let path = try wordArchive()
        let user = folder.appendingPathComponent("user")
        try FileManager.default.createDirectory(at: user.appendingPathComponent("languages"), withIntermediateDirectories: true)
        try Data("made up".utf8).write(to: user.appendingPathComponent("languages/other.ltf"))
        XCTAssertNotNil(try? StaffAttributeText.words(code: Self.madeUpCode, language: "made-up", archive: path, userFolder: user.path).get(),
                        "a language file of the player's own for another language")

        try Data("made up".utf8).write(to: user.appendingPathComponent("languages/made-up.ltf"))
        XCTAssertEqual(why(StaffAttributeText.words(code: Self.madeUpCode, language: "made-up", archive: path, userFolder: user.path)),
                       "there's a language file of your own named made-up, and FM might read that instead")

        try FileManager.default.createDirectory(at: folder.appendingPathComponent("languages"), withIntermediateDirectories: true)
        XCTAssertEqual(why(StaffAttributeText.words(code: Self.madeUpCode, language: "made-up", archive: path, userFolder: nil)),
                       "there's a languages folder beside FM's language file, and FM might read that instead")
    }

    func testTheLanguageOnlyAsATableNameInTheSetFMsMacBuildAsksFor() {
        let ours = MacLayout.Translations.ourPlatform
        XCTAssertEqual(try? StaffAttributeText.language(name: "made-up (us)", platform: ours).get(), nil, "a hyphen isn't in FM's names")
        XCTAssertEqual(try? StaffAttributeText.language(name: "made up (us)", platform: ours).get(), "made up (us)")
        XCTAssertEqual(try? StaffAttributeText.language(name: "made_up", platform: ours).get(), "made_up")
        let unread = "the game's language couldn't be read"
        for name in [nil, "", "../made", "made/up", "Made", "made.ltc", String(repeating: "a", count: 65)] {
            XCTAssertEqual(why(StaffAttributeText.language(name: name, platform: ours)), unread, name ?? "nil")
        }
        XCTAssertEqual(why(StaffAttributeText.language(name: "made", platform: 2)), "FM's string lookup uses texts FM Starship doesn't read")
        XCTAssertEqual(why(StaffAttributeText.language(name: "made", platform: nil)), "FM's string lookup uses texts FM Starship doesn't read")
    }

    func testTheArchiveInTheBundleOfTheCodeFMRuns() {
        XCTAssertEqual(StaffAttributeText.archive(pluginPath: "/Made/fm.app/Contents/PlugIns/game.bundle/Contents/MacOS/game"),
                       "/Made/fm.app/Contents/PlugIns/game.bundle/Contents/Resources/data/game_simulation/languages.fmf")
        XCTAssertNil(StaffAttributeText.archive(pluginPath: "/Made/up/game"))
        XCTAssertNil(StaffAttributeText.archive(pluginPath: ""))
    }

    func testTheWordsAreAskedForOnceARead() {
        var asked = 0, failures = 0
        let failed = StaffAttributeText.style(knowsWomen: true, asNumbers: { .success(false) }, words: {
            asked += 1
            return .failure(LanguageFile.NotRead("made-up failure"))
        }, failed: { _ in failures += 1 })
        XCTAssertEqual(asked, 1)
        XCTAssertEqual(failures, 1)
        XCTAssertEqual(failed.failure, "made-up failure")
        XCTAssertFalse(failed.style.isRead)

        asked = 0
        let words = (1...20).map { value in "Word \(StaffAttributeWords.valueBands.firstIndex { $0.contains(value) } ?? 0)" }
        let read = StaffAttributeText.style(knowsWomen: true, asNumbers: { .success(false) }, words: {
            asked += 1
            return .success((words, words))
        }, failed: { _ in failures += 1 })
        XCTAssertEqual(asked, 1, "once for all forty words")
        XCTAssertNil(read.failure)
        XCTAssertEqual(read.style.text(20, woman: true), words[19])
        XCTAssertNotEqual(words[19], "20")

        asked = 0
        let numbers = StaffAttributeText.style(knowsWomen: true, asNumbers: { .success(true) }, words: {
            asked += 1
            return .success((words, words))
        }, failed: { _ in })
        XCTAssertEqual(numbers.style, .numbers)
        XCTAssertEqual(asked, 0, "not at all when FM shows numbers")
    }
}
