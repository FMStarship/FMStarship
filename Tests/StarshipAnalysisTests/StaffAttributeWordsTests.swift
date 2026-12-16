@testable import StarshipAnalysis
import StarshipCore
import XCTest

/// Comparing staff shows their attributes as FM's words while FM is set to words, and still picks out the best by the number.
final class StaffAttributeWordsTests: XCTestCase {
    /// FM's bands, each worded by its lowest value: "man 12" for 12 to 14.
    private static let words = StaffAttributeWords(men: banded("man"), women: banded("woman"))!
    private static func banded(_ word: String) -> [String] {
        (1...20).map { value in "\(word) \(StaffAttributeWords.valueBands.first { $0.contains(value) }!.lowerBound)" }
    }

    private func session(_ style: StaffAttributeStyle, showHidden: Bool = true) -> AnalysisSession {
        let db = Database()
        db.staffAttributes = style
        return AnalysisSession(db: db, club: ChosenClub(team: 1, name: "Testing FC"), display: DisplayOptions(reveal: .hidden, showHidden: showHidden))
    }

    private func staff(_ uid: UInt32, tactics: UInt8, woman: Bool = false) -> Staff {
        let staff = Staff()
        staff.uid = uid
        staff.block = 1
        staff.isWoman = woman
        staff.attr = [UInt8](repeating: 6, count: staff.attr.count)
        staff.attr[Names.staffIndex["Tactical Knowledge"]!] = tactics
        staff.pers = [UInt8](repeating: 4, count: staff.pers.count)
        return staff
    }

    func testComparingStaffShowsFMsWords() throws {
        let people = [staff(1, tactics: 15), staff(2, tactics: 16, woman: true)]
        let rows = CompareReport(people: people, session: session(.words(Self.words))).rows()
        let tactics = try XCTUnwrap(rows.first { $0.label == "Tactical Knowledge" })
        XCTAssertEqual(tactics.cells, ["man 15", "woman 15"])
        XCTAssertEqual(tactics.best, [false, true], "the best is still the higher number")
        XCTAssertEqual(rows.first { $0.label == "Adaptability" }?.cells, ["man 4", "woman 4"])
        let hidden = Names.staffAttrs.first { !Names.staffShown.contains($0) && !$0.hasPrefix("Unnamed") }!
        XCTAssertEqual(rows.first { $0.label == hidden }?.cells, ["6", "6"], "a hidden attribute stays a number")
    }

    func testComparingStaffShowsNumbersWhileFMDoes() throws {
        let people = [staff(1, tactics: 15), staff(2, tactics: 16)]
        for style in [StaffAttributeStyle.numbers, .snapshot] {
            let rows = CompareReport(people: people, session: session(style)).rows()
            XCTAssertEqual(rows.first { $0.label == "Tactical Knowledge" }?.cells, ["15", "16"])
        }
    }
}
