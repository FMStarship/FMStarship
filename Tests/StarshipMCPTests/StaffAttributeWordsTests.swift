import StarshipAnalysis
import StarshipCore
@testable import StarshipMCP
import StarshipSearch
import XCTest

/// The server gives a member of staff's attributes as FM shows them: FM's words while FM is set to words, the numbers while
/// it's set to numbers or its setting wasn't read. The world's staff have 12 in every shown attribute and 19 in the hidden ones.
final class StaffAttributeWordsTests: XCTestCase {
    /// FM's bands, each worded by its lowest value: "man 12" for 12 to 14.
    private static let words = StaffAttributeWords(men: banded("man"), women: banded("woman"))!
    private static func banded(_ word: String) -> [String] {
        (1...20).map { value in "\(word) \(StaffAttributeWords.valueBands.first { $0.contains(value) }!.lowerBound)" }
    }

    override func tearDown() {
        GameRules.engine = nil
        RulesState.shared.fill(Database())
        super.tearDown()
    }

    private func harness(_ style: StaffAttributeStyle, hidden: Bool = true) -> Harness {
        let harness = Harness(hidden: hidden)
        harness.source.database.staffAttributes = style
        return harness
    }

    func testAPersonsAttributesAreFMsWords() throws {
        let harness = harness(.words(Self.words))
        let person = try harness.answer("person", ["uid": 500, "kind": "staff"])
        XCTAssertEqual(person["Attributes"]?["Tactical Knowledge"], "man 12")
        XCTAssertEqual(person["Attributes"]?["Adaptability"], "man 12")
        let hidden = try XCTUnwrap(Columns.forStaff().first { $0.group == "Hidden" && StaffFilter.hiddenRuleAttributes.contains($0.name) })
        XCTAssertEqual(person["Hidden"]?[hidden.name]?.int, 19, "FM shows no hidden attribute, so it stays a number")
        XCTAssertTrue(try harness.answer("game_status")["staff_attributes"]?.string?.hasPrefix("FM's words, as FM is set to show them: 1-3 man 1 (for a woman: woman 1), 4-6 man 4 (for a woman: woman 4), ") ?? false)
    }

    func testWithHiddenAttributesOffTheHiddenOnesAreGoneAndTheShownOnesStillWords() throws {
        let harness = harness(.words(Self.words), hidden: false)
        let person = try harness.answer("person", ["uid": 500, "kind": "staff"])
        XCTAssertEqual(person["Attributes"]?["Tactical Knowledge"], "man 12")
        XCTAssertNil(person["Hidden"], "off means gone")
        let search = try harness.answer("search_staff", ["rules": [["attribute": "Tactical Knowledge", "at_least": 12]]])
        XCTAssertFalse(search.rowsByName.isEmpty)
        XCTAssertTrue(search.rowsByName.allSatisfy { $0["Tactical Knowledge"] == "man 12" })
    }

    func testAWomansAttributesAreFMsWordsForAWoman() throws {
        let harness = harness(.words(Self.words))
        harness.source.database.staff.first { $0.uid == 500 }?.isWoman = true
        let person = try harness.answer("person", ["uid": 500, "kind": "staff"])
        XCTAssertEqual(person["Attributes"]?["Tactical Knowledge"], "woman 12")
    }

    func testSearchesRecommendationsAndComparisonsUseTheWords() throws {
        let harness = harness(.words(Self.words))
        let search = try harness.answer("search_staff", ["rules": [["attribute": "Tactical Knowledge", "at_least": 12]]])
        XCTAssertFalse(search.rowsByName.isEmpty, "a rule still takes a number")
        XCTAssertTrue(search.rowsByName.allSatisfy { $0["Tactical Knowledge"] == "man 12" })

        let recommended = try harness.answer("recommend_staff", ["role": "Assistant Manager", "only_join": false]).rowsByName
        XCTAssertFalse(recommended.isEmpty)
        XCTAssertTrue(recommended.allSatisfy { $0["Key attributes"] == "Tac man 12, Man man 12, JPA man 12, Mot man 12" },
                      "\(recommended.map { $0["Key attributes"] ?? .null })")

        let compare = try harness.answer("compare", ["uids": [500, 502]])
        let tactics = compare["rows"]?.array?.first { $0.array?.first == "Tactical Knowledge" }
        XCTAssertEqual(tactics, ["Tactical Knowledge", "man 12", "man 12"])
    }

    func testNumbersWhileFMShowsNumbersOrItsSettingIsntRead() throws {
        for style in [StaffAttributeStyle.numbers, .notRead("FM's setting for staff attributes couldn't be read")] {
            let harness = harness(style)
            let person = try harness.answer("person", ["uid": 500, "kind": "staff"])
            XCTAssertEqual(person["Attributes"]?["Tactical Knowledge"]?.int, 12)
            XCTAssertEqual(try harness.answer("game_status")["staff_attributes"]?.string, style.note)
        }
    }
}
