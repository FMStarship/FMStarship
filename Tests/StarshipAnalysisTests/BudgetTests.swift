@testable import StarshipAnalysis
@testable import StarshipCore
import XCTest

/// The transfer budget is what FM shows as Available, not the budget the board last set.
final class BudgetTests: XCTestCase {
    /// Molde's CLUB_FINANCE words on a real save, 23/7/2028. FM showed Available Kr 9.01M, which is £716,735.
    /// The next word, £2,393,703 (Kr 30.12M), is what the app used to show.
    private func molde() -> [UInt8] {
        var record = [UInt8](repeating: 0, count: 0x818)
        func put(_ value: Int32, at offset: Int) {
            withUnsafeBytes(of: value.littleEndian) { record.replaceSubrange(offset..<offset + 4, with: $0) }
        }
        put(716_735, at: 0x7c4)
        put(2_393_703, at: 0x7c8)
        put(4_246_837, at: 0x7cc)
        put(196_429, at: 0x808)
        put(145_108, at: 0x814)
        return record
    }

    func testTheTransferBudgetIsWhatIsLeftToSpend() {
        XCTAssertEqual(GameReader.budget(molde()).transfer, 716_735)
    }

    func testWageRoomIsTheWageBudgetLessTheWagesPaid() {
        XCTAssertEqual(GameReader.budget(molde()).wageRoom, 51_321)
    }

    /// Barcelona's words on a real save, 8/9/2026: wages £27,010 a week over the wage budget, which FM Starship shows.
    func testAClubOverItsWageBudgetHasWageRoomBelowZero() {
        var record = molde()
        withUnsafeBytes(of: Int32(4_679_392).littleEndian) { record.replaceSubrange(0x808..<0x80c, with: $0) }
        withUnsafeBytes(of: Int32(4_706_402).littleEndian) { record.replaceSubrange(0x814..<0x818, with: $0) }
        XCTAssertEqual(GameReader.budget(record).wageRoom, -27_010)
    }

    /// The Dashboard's tile shows how far over, in red, and a club with room left keeps the usual colour.
    func testTheDashboardShowsWageRoomBelowZeroInRed() {
        let db = Database()
        db.gameDate = GameDate.checked(year: 2026, dayOfYear: 251)
        db.budgets = [1: (transfer: 21_484_029, wageRoom: -27_010)]
        let session = AnalysisSession(db: db, club: ChosenClub(team: 1, name: "Barcelona"), display: DisplayOptions(reveal: .numbers, showHidden: true))
        var room = ClubDashboard(session: session).facts.first { $0.label == "Wage room" }
        XCTAssertEqual(room?.value, "-£27,010 p/w")
        XCTAssertEqual(room?.tone, .bad)
        XCTAssertNil(ClubDashboard(session: session).facts.first { $0.label == "Transfer budget" }?.tone)

        db.budgets = [1: (transfer: 21_484_029, wageRoom: 51_321)]
        room = ClubDashboard(session: session).facts.first { $0.label == "Wage room" }
        XCTAssertEqual(room?.value, "£51,321 p/w")
        XCTAssertNil(room?.tone)
    }
}
