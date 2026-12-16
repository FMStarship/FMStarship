@testable import StarshipCore
import Darwin
import XCTest

/// `PreferenceReader` follows FM's lookup for a yes/no preference in made-up memory laid out as `MacLayout.Preferences`
/// says: the category's own entries, then three layers while FM's scope is that category, then, where FM would, the one
/// file in FM's preferences folder, then the defaults and the getter's own default. Every address and value here is made
/// up, and the folder is a temporary one.
final class PreferenceReaderTests: XCTestCase {
    typealias P = MacLayout.Preferences
    private static let code: UInt32 = 0x644e_704e  // "dNpN"

    /// Made-up memory: bump-allocated, read back through `GameProcess` as the plugin reads FM.
    private final class Memory {
        let size = 0x10000
        let base: UnsafeMutableRawPointer
        var used = 0x100
        init() { base = mmap(nil, size, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANON, -1, 0)! }
        deinit { munmap(base, size) }
        var start: Int64 { Int64(Int(bitPattern: base)) }
        func allocate(_ bytes: Int) -> Int64 {
            defer { used += (bytes + 15) & ~15 }
            return start + Int64(used)
        }
        func put<T>(_ value: T, at address: Int64) { base.storeBytes(of: value, toByteOffset: Int(address - start), as: T.self) }
        var process: GameProcess {
            GameProcess.inside(plugin: (base: start, size: Int64(size), path: "/made-up/game_plugin"), regions: [(base: start, size: Int64(size), writable: true)])
        }
    }

    private var memory: Memory!
    private var globals: PreferenceReader.Globals!
    private var preferences: Int64 = 0, key: Int64 = 0, category: Int64 = 0, scope: Int64 = 0, boolClass: Int64 = 0
    private var storeVtable: Int64 = 0
    private var folder: URL!

    override func setUp() {
        super.setUp()
        memory = Memory()
        let g = memory.allocate(40)
        storeVtable = memory.allocate(0x20)
        globals = .init(preferences: g, key: g + 8, category: g + 16, scope: g + 24, bool: g + 32, store: storeVtable)
        preferences = memory.allocate(0x100)
        key = memory.allocate(16)
        category = memory.allocate(16)
        scope = memory.allocate(0x20)
        boolClass = memory.allocate(0x40)
        memory.put(preferences, at: globals.preferences)
        memory.put(key, at: globals.key)
        memory.put(category, at: globals.category)
        memory.put(scope, at: globals.scope)
        memory.put(boolClass, at: globals.bool)
        memory.put(Self.code, at: key + Int64(P.keyCode))
        memory.put(category, at: scope + Int64(P.scopeCategory))
    }

    override func tearDown() {
        memory = nil
        if let folder { try? FileManager.default.removeItem(at: folder) }
        super.tearDown()
    }

    /// FM's text: a 32-bit length, then UTF-8.
    private func text(_ string: String) -> Int64 {
        let bytes = Array(string.utf8), address = memory.allocate(4 + bytes.count)
        memory.put(UInt32(bytes.count), at: address)
        for (index, byte) in bytes.enumerated() { memory.put(byte, at: address + 4 + Int64(index)) }
        return address
    }

    /// FM set to read its preferences folder, with its store for it holding `path` (a new temporary folder by default),
    /// and the key named "made_up_preference".
    @discardableResult
    private func folderStore(_ path: String? = nil, vtable: Int64? = nil) -> URL {
        if folder == nil {
            folder = FileManager.default.temporaryDirectory.appendingPathComponent("PreferenceReaderTests-\(UUID().uuidString)")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let store = memory.allocate(0x100), holder = memory.allocate(0x20)
        memory.put(vtable ?? storeVtable, at: store)
        memory.put(holder, at: store + Int64(P.storeFolder))
        memory.put(text(path ?? folder.path + "/"), at: holder + Int64(P.folderPath))
        memory.put(store, at: preferences + Int64(P.store))
        memory.put(text("made_up_preference"), at: key)
        memory.put(UInt8(1), at: preferences + Int64(P.flags))
        return folder
    }

    private func file(_ contents: String, named name: String = "made_up_preference.xml") throws {
        try Data(contents.utf8).write(to: folder.appendingPathComponent(name))
    }

    private static func yesNoFile(_ value: String) -> String { "<record>\n\t<boolean id=\"value\" value=\"\(value)\"/>\n</record>\n" }

    private func yesNo(_ value: Bool, vtable: Int64? = nil) -> Int64 {
        let object = memory.allocate(16)
        memory.put(vtable ?? boolClass + Int64(P.boolVtable), at: object)
        memory.put(UInt8(value ? 1 : 0), at: object + Int64(P.boolValue))
        return object
    }

    /// A vector of entries, (begin, end) at `at`: `code` with `value`, after another preference.
    private func entries(at: Int64, _ value: Int64, code: UInt32 = code) {
        let begin = memory.allocate(2 * P.entrySize)
        memory.put(UInt32(0x6f74_6865), at: begin)
        memory.put(yesNo(true), at: begin + Int64(P.entryValue))
        memory.put(code, at: begin + Int64(P.entrySize))
        memory.put(value, at: begin + Int64(P.entrySize + P.entryValue))
        memory.put(begin, at: at)
        memory.put(begin + Int64(2 * P.entrySize), at: at + 8)
    }

    /// The category map: a root for another category on the left of this one's node, as a tree ordered by address.
    private func categoryEntries(_ value: Int64) {
        let node = memory.allocate(0x40), other = memory.allocate(0x40)
        memory.put(category, at: node + Int64(P.nodeKey))
        memory.put(category + 0x1000, at: other + Int64(P.nodeKey))
        memory.put(node, at: other + Int64(P.nodeLeft))
        memory.put(other, at: preferences + Int64(P.categories))
        entries(at: node + Int64(P.nodeEntries), value)
    }

    private func read(otherwise: Bool = false) -> Result<Bool, PreferenceReader.NotRead> {
        PreferenceReader.yesNo(in: memory.process, globals, otherwise: otherwise,
                               allowedFolder: FileManager.default.temporaryDirectory.standardizedFileURL.path + "/")
    }

    private func why(_ result: Result<Bool, PreferenceReader.NotRead>) -> String? {
        if case .failure(let notRead) = result { return notRead.description }
        return nil
    }

    func testTheValueFMHoldsForTheScope() {
        entries(at: preferences + Int64(P.layers[2]), yesNo(false))
        XCTAssertEqual(try read(otherwise: true).get(), false)
        entries(at: preferences + Int64(P.layers[2]), yesNo(true))
        XCTAssertEqual(try read().get(), true)
    }

    func testAnEarlierLayerComesFirst() {
        entries(at: preferences + Int64(P.layers[2]), yesNo(false))
        entries(at: preferences + Int64(P.layers[0]), yesNo(true))
        XCTAssertEqual(try read().get(), true)
    }

    func testTheCategorysOwnValueComesBeforeTheLayers() {
        entries(at: preferences + Int64(P.layers[2]), yesNo(false))
        categoryEntries(yesNo(true))
        XCTAssertEqual(try read().get(), true)
    }

    func testOutsideTheScopeOnlyTheCategorysOwnValueCounts() {
        memory.put(category + 0x2000, at: scope + Int64(P.scopeCategory))
        entries(at: preferences + Int64(P.layers[2]), yesNo(true))
        XCTAssertEqual(try read().get(), false, "FM's default, with nothing else to go by")
        categoryEntries(yesNo(true))
        XCTAssertEqual(try read().get(), true)
    }

    func testTheFileInFMsPreferencesFolderWhereFMWouldReadIt() throws {
        folderStore()
        entries(at: preferences + Int64(P.defaults), yesNo(false))
        try file(Self.yesNoFile("true"))
        XCTAssertEqual(try read().get(), true)
        try file(Self.yesNoFile("false"))
        XCTAssertEqual(try read(otherwise: true).get(), false)
        entries(at: preferences + Int64(P.layers[2]), yesNo(true))
        XCTAssertEqual(try read().get(), true, "found in memory before FM would go to the folder")
    }

    func testTheFolderOnlyWhenFMIsSetToReadIt() throws {
        folderStore()
        try file(Self.yesNoFile("true"))
        memory.put(UInt8(0), at: preferences + Int64(P.flags))
        XCTAssertEqual(try read().get(), false, "FM's default, as FM doesn't go to the folder")
    }

    func testWithoutTheFileFMGoesOnToTheDefaults() {
        folderStore()
        entries(at: preferences + Int64(P.defaults), yesNo(true))
        XCTAssertEqual(try read().get(), true)
        memory.put(Int64(0), at: preferences + Int64(P.defaults))
        memory.put(Int64(0), at: preferences + Int64(P.defaults) + 8)
        XCTAssertEqual(try read(otherwise: true).get(), true)
        XCTAssertEqual(try read(otherwise: false).get(), false)
    }

    func testNotReadWhenTheFileIsntAYesOrNo() throws {
        folderStore()
        try file("<record>\n\t<unsigned id=\"value\" value=\"1\"/>\n</record>\n")
        XCTAssertEqual(why(read()), "the preference's file isn't a yes or no")
        try file(Self.yesNoFile("maybe"))
        XCTAssertEqual(why(read()), "the preference's file isn't a yes or no")
        try file("<record><boolean id=\"value\" value=\"true\"/><boolean id=\"value\" value=\"false\"/></record>")
        XCTAssertEqual(why(read()), "the preference's file isn't a yes or no")
        try file("not a record")
        XCTAssertEqual(why(read()), "the preference's file isn't a yes or no")
    }

    func testNotReadWhenTheFolderIsntCertain() throws {
        let unsure = "FM would read the preference from its preferences folder, which FM Starship couldn't find for certain"
        folderStore(vtable: storeVtable + 0x10)
        XCTAssertEqual(why(read()), unsure, "not FM's store")
        folderStore("made-up/relative/")
        XCTAssertEqual(why(read()), unsure)
        let outside = "FM would read the preference from a folder outside Sports Interactive's, which FM Starship doesn't look in"
        folderStore(NSHomeDirectory() + "/Documents/made-up/")
        XCTAssertEqual(why(read()), outside, "never the Documents folder")
        folderStore(NSHomeDirectory() + "/documents/made-up/")
        XCTAssertEqual(why(read()), outside, "in any case")
        folderStore(FileManager.default.temporaryDirectory.path + "/made-up/../../")
        XCTAssertEqual(why(read()), outside, "nor out of it by ..")
        folderStore()
        try file("{}", named: "made_up_preference.json")
        XCTAssertEqual(why(read()), unsure, "a file FM might read in place of the .xml")
        try FileManager.default.removeItem(at: folder.appendingPathComponent("made_up_preference.json"))
        memory.put(text("a_category"), at: category)
        XCTAssertEqual(why(read()), unsure, "a category with a name has a folder of its own")
        memory.put(Int64(0), at: category)
        memory.put(Int64(0), at: preferences + Int64(P.store))
        XCTAssertEqual(why(read()), unsure)
    }

    func testAnEntryWithNoValueSendsFMToTheNextPlace() {
        // As FM does, the first entry with the code decides: with no value there, the layer is passed over.
        let begin = memory.allocate(2 * P.entrySize)
        memory.put(Self.code, at: begin)
        memory.put(Self.code, at: begin + Int64(P.entrySize))
        memory.put(yesNo(true), at: begin + Int64(P.entrySize + P.entryValue))
        memory.put(begin, at: preferences + Int64(P.layers[2]))
        memory.put(begin + Int64(2 * P.entrySize), at: preferences + Int64(P.layers[2]) + 8)
        entries(at: preferences + Int64(P.defaults), yesNo(false))
        XCTAssertEqual(try read(otherwise: true).get(), false)
    }

    func testTheDefaultsThenTheGettersOwnDefault() {
        entries(at: preferences + Int64(P.defaults), yesNo(true))
        XCTAssertEqual(try read().get(), true)
        memory.put(Int64(0), at: preferences + Int64(P.defaults))
        memory.put(Int64(0), at: preferences + Int64(P.defaults) + 8)
        XCTAssertEqual(try read(otherwise: true).get(), true)
        XCTAssertEqual(try read(otherwise: false).get(), false)
    }

    func testAKeyWhoseCodeIsNullUsesItsOtherCode() {
        memory.put(P.null, at: key + Int64(P.keyCode))
        memory.put(Self.code, at: key + Int64(P.keyCodeIfNull))
        entries(at: preferences + Int64(P.layers[2]), yesNo(true))
        XCTAssertEqual(try read().get(), true)
    }

    func testNotReadWhenItIsntAYesOrNo() {
        entries(at: preferences + Int64(P.layers[2]), yesNo(true, vtable: boolClass + 0x30))
        XCTAssertEqual(why(read()), "the preference's value isn't a yes or no")
        let odd = yesNo(true)
        memory.put(UInt8(7), at: odd + Int64(P.boolValue))
        entries(at: preferences + Int64(P.layers[2]), odd)
        XCTAssertEqual(why(read()), "the preference's value isn't a yes or no")
    }

    func testNotReadWhileFMIsChangingIt() {
        entries(at: preferences + Int64(P.layers[2]), yesNo(true))
        let list = memory.allocate(16)
        memory.put(key, at: list + 8)
        memory.put(list, at: preferences + Int64(P.changing))
        memory.put(list + 16, at: preferences + Int64(P.changing) + 8)
        XCTAssertEqual(why(read()), "FM was changing the preference")
    }

    func testNotReadWithoutFMsPreferences() {
        memory.put(Int64(0), at: globals.preferences)
        XCTAssertEqual(why(read()), "FM's preferences aren't set up")
    }
}
