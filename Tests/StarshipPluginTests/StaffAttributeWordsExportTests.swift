@testable import FMStarshipUI
import StarshipCore
import StarshipFiles
import StarshipSearch
import XCTest

/// A staff export shows FM's words where the list does, while CSV keeps its raw values, as it does for every formatted column.
/// The export is made off the main thread, so it's given the style rather than reading the shared one.
@MainActor
final class StaffAttributeWordsExportTests: XCTestCase {
    /// FM's bands, each worded by its lowest value: "man 15" for 15 to 17.
    private static let words = StaffAttributeWords(men: banded("man"), women: banded("woman"))!
    private static func banded(_ word: String) -> [String] {
        (1...20).map { value in "\(word) \(StaffAttributeWords.valueBands.first { $0.contains(value) }!.lowerBound)" }
    }

    private static let hidden = Names.staffAttrs.first { !Names.staffShown.contains($0) && !$0.hasPrefix("Unnamed") }!

    private func staff() -> Staff {
        let staff = Staff()
        staff.block = 1
        staff.commonName = "Ola Nordmann"
        staff.attr = [UInt8](repeating: 3, count: staff.attr.count)
        staff.attr[Names.staffIndex["Tactical Knowledge"]!] = 17
        staff.attr[Names.staffIndex[Self.hidden]!] = 19
        staff.pers = [UInt8](repeating: 3, count: staff.pers.count)
        staff.prepare()
        return staff
    }

    private func export(_ format: ExportFormat, showHidden: Bool = false, style: StaffAttributeStyle? = nil) -> String {
        let columns = Columns.forStaff().filter { ["Name", "Tactical Knowledge", Self.hidden].contains($0.name) }
        let data = AppModel.exportFile(format, columns: columns, rows: [staff()], showHidden: showHidden, showAbility: false,
                                       reveal: .hidden, staffAttributes: style ?? .words(Self.words), title: "Test")
        return String(decoding: data, as: UTF8.self)
    }

    func testAWebPageAndATextTableShowFMsWords() {
        XCTAssertTrue(export(.html).contains(">man 15</td>"))
        XCTAssertTrue(export(.txt).contains("man 15"))
        XCTAssertFalse(export(.html, style: .numbers).contains("man 15"))
    }

    func testCSVKeepsTheNumber() {
        let csv = export(.csv)
        XCTAssertTrue(csv.contains("Ola Nordmann,17"), csv)
        XCTAssertFalse(csv.contains("man 15"))
    }

    func testWithHiddenAttributesOffTheHiddenOnesAreGoneAndTheShownOnesStillWords() {
        let page = export(.html)
        XCTAssertTrue(page.contains(">man 15</td>"))
        XCTAssertFalse(page.contains(Self.hidden), "a hidden column isn't in the export at all")
        XCTAssertFalse(page.contains(">19<"))
        let shown = export(.html, showHidden: true)
        XCTAssertTrue(shown.contains(Self.hidden))
        XCTAssertTrue(shown.contains(">19</td>"), "FM has no word for a hidden attribute, so it's the number")
    }
}
