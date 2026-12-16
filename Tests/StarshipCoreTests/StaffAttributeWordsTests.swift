@testable import StarshipCore
import XCTest

/// FM shows staff attributes as its words or as numbers, by its own setting. The words come from FM, so these are stand-ins.
final class StaffAttributeWordsTests: XCTestCase {
    /// FM's bands as its word function picks them: 20, 18, 15, 12, 10, 7 and 4 and up, and below.
    private static func band(_ value: Int) -> Int { StaffAttributeWords.valueBands.firstIndex { $0.contains(value) }! }
    static let words = StaffAttributeWords(men: (1...20).map { "band \(band($0))" }, women: (1...20).map { "band \(band($0)) (f)" })!

    func testAWordForEachValueOrNone() {
        XCTAssertNil(StaffAttributeWords(men: Array(repeating: "x", count: 19), women: Array(repeating: "x", count: 20)))
        XCTAssertNil(StaffAttributeWords(men: Array(repeating: "x", count: 20), women: Array(repeating: "", count: 20)),
                     "a word FM didn't give back means none")
        let words = Self.words
        XCTAssertEqual(words.word(1, woman: false), "band 0")
        XCTAssertEqual(words.word(17, woman: false), "band 5")
        XCTAssertEqual(words.word(20, woman: true), "band 7 (f)")
        XCTAssertNil(words.word(0, woman: false))
        XCTAssertNil(words.word(21, woman: false))
    }

    func testBandsSayWhichValuesEachWordStandsFor() {
        let same = StaffAttributeWords(men: Self.words.men, women: Self.words.men)!
        XCTAssertFalse(same.differForWomen)
        XCTAssertEqual(same.bands, "1-3 band 0, 4-6 band 1, 7-9 band 2, 10-11 band 3, 12-14 band 4, 15-17 band 5, 18-19 band 6, 20 band 7")
        XCTAssertTrue(Self.words.differForWomen)
        XCTAssertTrue(Self.words.bands.hasPrefix("1-3 band 0 (for a woman: band 0 (f)), 4-6 band 1 (for a woman: band 1 (f)), "),
                      "a woman's word too where it differs")
        var women = Self.words.men
        for value in 20...20 { women[value - 1] = "band 7 (f)" }
        XCTAssertTrue(StaffAttributeWords(men: Self.words.men, women: women)!.bands.hasSuffix("18-19 band 6, 20 band 7 (for a woman: band 7 (f))"))
    }

    func testWordsThatDontKeepToFMsBandsArentFMs() {
        var men = Self.words.men
        men[12] = "something else"   // 13, inside 12-14
        XCTAssertNil(StaffAttributeWords(men: men, women: Self.words.women), "a word changing inside a band")
        men = Self.words.men
        for value in 15...17 { men[value - 1] = men[11] }   // 15-17 worded as 12-14
        XCTAssertNil(StaffAttributeWords(men: men, women: Self.words.women), "one word for two bands")
        XCTAssertNil(StaffAttributeWords(men: (1...20).map { "\($0)" }, women: (1...20).map { "\($0)" }), "a word for each value")
        XCTAssertNil(StaffAttributeWords(men: Self.words.men, women: Array(repeating: "same", count: 20)), "the women's are checked too")
    }

    // MARK: Deciding from FM's answers

    private func decide(numbers: Bool? = false, knowsWomen: Bool = true, words: StaffAttributeWords? = StaffAttributeWordsTests.words,
                        word: ((Int, Bool) -> String?)? = nil) -> StaffAttributeStyle {
        StaffAttributeStyle.decide(asNumbers: { numbers }, word: word ?? { value, woman in words?.word(value, woman: woman) },
                                   knowsWomen: knowsWomen)
    }

    func testFMsWordsWhenItsSetToWordsAndEveryWordKeepsToItsBands() {
        XCTAssertEqual(decide(), .words(Self.words))
    }

    func testNumbersWhenFMsSetToNumbersWithoutAskingForWords() {
        var asked = 0
        XCTAssertEqual(decide(numbers: true, word: { _, _ in asked += 1; return nil }), .numbers)
        XCTAssertEqual(asked, 0)
    }

    func testNotReadWhenTheSettingIsnt() {
        XCTAssertEqual(decide(numbers: nil), .notRead("FM's setting for staff attributes couldn't be read"))
    }

    func testNotReadWhenOneWordIsMissingOrEmpty() {
        let missing = decide(word: { value, woman in value == 13 && woman ? nil : Self.words.word(value, woman: woman) })
        XCTAssertEqual(missing, .notRead("FM's words for staff attributes couldn't be read"))
        XCTAssertEqual(missing.note, "FM's words for staff attributes couldn't be read, so numbers")
        XCTAssertEqual(decide(word: { value, woman in value == 1 ? "" : Self.words.word(value, woman: woman) }),
                       .notRead("FM's words for staff attributes couldn't be read"))
    }

    func testNotReadWhenTheWordsDontKeepToFMsBands() {
        XCTAssertEqual(decide(word: { value, _ in "word \(value)" }), .notRead("FM's words for staff attributes didn't keep to FM's bands"))
        XCTAssertEqual(decide(word: { value, woman in value == 20 ? "band 6" : Self.words.word(value, woman: woman) }),
                       .notRead("FM's words for staff attributes didn't keep to FM's bands"))
    }

    func testNumbersWhenAWomansWordsDifferAndTheReadCouldntTellWhosAWoman() {
        XCTAssertEqual(decide(knowsWomen: false),
                       .notRead("FM words a woman's staff attributes differently, and this read couldn't tell who's a woman"))
        let same = StaffAttributeWords(men: Self.words.men, women: Self.words.men)!
        XCTAssertEqual(decide(knowsWomen: false, words: same), .words(same), "no guess needed when a woman's words are a man's")
    }

    func testWhyTheyWerentReadGoesInTheLogWithTheEnginesFailure() {
        var logged: [String] = []
        let style = StaffAttributeStyle.notRead("FM's words for staff attributes couldn't be read")
        XCTAssertEqual(GameReader.logged(style, failure: "the sandbox stopped", log: { logged.append($0) }), style)
        XCTAssertEqual(GameReader.logged(.numbers, failure: nil, log: { logged.append($0) }), .numbers)
        XCTAssertEqual(logged, ["Staff attributes: FM's words for staff attributes couldn't be read, so numbers (the sandbox stopped)"])
    }

    func testNumbersWithoutTheGamesRules() {
        let style = GameReader.staffAttributeStyle(engine: nil, knowsWomen: true) { _ in }
        XCTAssertFalse(style.isRead)
        XCTAssertEqual(style.note, "Not read: FM Starship's rules don't run on this build of FM, so numbers")
        XCTAssertEqual(style.text(16, woman: false), "16")
    }

    private func staff(woman: Bool) -> Staff {
        let staff = Staff()
        staff.isWoman = woman
        staff.attr = [UInt8](repeating: 16, count: staff.attr.count)
        staff.pers = [UInt8](repeating: 9, count: staff.pers.count)
        return staff
    }

    func testAShownAttributeIsFMsWordAndAHiddenOneStaysANumber() {
        let words = StaffAttributeStyle.words(Self.words)
        let man = staff(woman: false), woman = staff(woman: true)
        XCTAssertEqual(words.text(man, "Tactical Knowledge"), "band 5")
        XCTAssertEqual(words.text(woman, "Tactical Knowledge"), "band 5 (f)", "FM's form of the word for a woman")
        XCTAssertEqual(words.text(man, "Adaptability"), "band 2", "FM shows a member of staff's Adaptability with the rest")
        let hidden = Names.staffAttrs.first { !Names.staffShown.contains($0) && !$0.hasPrefix("Unnamed") }!
        XCTAssertEqual(words.text(man, hidden), "16", "FM shows no hidden attribute, so it has no word for one")
        XCTAssertEqual(words.text(0, woman: false), "0")
    }

    func testNumbersWhenFMShowsNumbersOrItsSettingIsntKnown() {
        let man = staff(woman: false)
        for style in [StaffAttributeStyle.numbers, .snapshot, .notRead("FM's setting for staff attributes couldn't be read")] {
            XCTAssertEqual(style.text(man, "Tactical Knowledge"), "16")
        }
        XCTAssertTrue(StaffAttributeStyle.numbers.isRead)
        XCTAssertFalse(StaffAttributeStyle.snapshot.isRead)
        XCTAssertEqual(StaffAttributeStyle.notRead("FM's words for staff attributes couldn't be read").note,
                       "FM's words for staff attributes couldn't be read, so numbers")
        XCTAssertEqual(StaffAttributeStyle.numbers.note, "Numbers, as FM is set to show them")
        XCTAssertTrue(StaffAttributeStyle.words(Self.words).note.hasSuffix(": " + Self.words.bands))
        XCTAssertEqual(Database().staffAttributes, .snapshot, "a database that wasn't read with the game's rules has numbers")
    }
}
