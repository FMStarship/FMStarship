import StarshipCore
@testable import StarshipSearch
import XCTest

/// The staff list shows a shown attribute as FM's word while FM is set to words, and still sorts and filters by the number.
final class StaffAttributeWordsTests: XCTestCase {
    /// FM's bands, each worded by its lowest value: "man 12" for 12 to 14.
    private static let words = StaffAttributeWords(men: banded("man"), women: banded("woman"))!
    private static func banded(_ word: String) -> [String] {
        (1...20).map { value in "\(word) \(StaffAttributeWords.valueBands.first { $0.contains(value) }!.lowerBound)" }
    }

    override func tearDown() {
        RulesState.shared.fill(Database())
        super.tearDown()
    }

    private func use(_ style: StaffAttributeStyle) {
        let db = Database()
        db.staffAttributes = style
        RulesState.shared.fill(db)
    }

    private func staff(_ tactics: UInt8, woman: Bool = false) -> Staff {
        let staff = Staff()
        staff.isWoman = woman
        staff.attr = [UInt8](repeating: 5, count: staff.attr.count)
        staff.attr[Names.staffIndex["Tactical Knowledge"]!] = tactics
        staff.pers = [UInt8](repeating: 5, count: staff.pers.count)
        staff.prepare()
        return staff
    }

    private func column(_ name: String) -> Col { Columns.forStaff().first { $0.name == name }! }

    func testAShownAttributeIsFMsWordColouredByItsNumber() {
        use(.words(Self.words))
        let tactics = column("Tactical Knowledge")
        let strong = tactics.cell(staff(17), reveal: .exact)
        XCTAssertEqual(strong.text, "man 15")
        XCTAssertEqual(strong.tone, .good)
        XCTAssertTrue(strong.bold)
        XCTAssertEqual(tactics.cell(staff(3), reveal: .exact).tone, .muted)
        XCTAssertEqual(tactics.cell(staff(17, woman: true), reveal: .exact).text, "woman 15")
        XCTAssertEqual(column("Adaptability").cell(staff(17), reveal: .exact).text, "man 4")
        XCTAssertEqual(tactics.get(staff(17)), .int(17), "the value underneath is still the number")
    }

    func testTheWordsSortByTheirNumbers() {
        use(.words(Self.words))
        let people = [staff(9), staff(17), staff(12)]
        let sorted = Columns.sortRows(people, by: column("Tactical Knowledge"), descending: true)
        XCTAssertEqual(sorted.map { $0.a("Tactical Knowledge") }, [17, 12, 9])
    }

    func testAHiddenAttributeStaysANumber() throws {
        use(.words(Self.words))
        let hidden = try XCTUnwrap(Columns.forStaff().first { $0.group == "Hidden" })
        XCTAssertFalse(hidden.worded)
        XCTAssertEqual(hidden.cell(staff(17), reveal: .exact).text, "5")
    }

    func testNumbersWhileFMShowsNumbersOrItsSettingIsntKnown() {
        for style in [StaffAttributeStyle.numbers, .snapshot] {
            use(style)
            XCTAssertEqual(column("Tactical Knowledge").cell(staff(17), reveal: .exact).text, "17")
        }
    }
}
