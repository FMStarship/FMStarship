@testable import StarshipAnalysis
import StarshipCore
@testable import StarshipSearch
import XCTest

/// FM gives some people no ID at first: their uid is its placeholder, which several have at once, as eight staff FM made
/// together at the start of a Barcelona save did. Nothing may take one of them for another.
final class NoIDTests: XCTestCase {
    private static let club = "Testing FC"

    private func coach(_ name: String, uid: UInt32, block: Int64, stars: [Double]) -> Staff {
        let coach = Staff()
        coach.uid = uid
        coach.block = block
        coach.index = UInt32(block & 0xffff)
        coach.commonName = name
        coach.club = Self.club
        coach.clubFull = Self.club
        coach.squad = "First team"
        coach.job = "Coach"
        coach.age = 45
        coach.stars = stars
        coach.prepare()
        return coach
    }

    /// Two coaches FM hasn't given an ID yet, each the club's best in two areas, and nobody else coaching.
    private func session() -> AnalysisSession {
        let db = Database()
        db.players = (1...11).map { uid in
            let player = Player()
            player.uid = UInt32(uid)
            player.block = Int64(uid)
            player.club = Self.club
            player.clubFull = Self.club
            player.squad = "First team"
            player.age = 26
            return player
        }
        db.staff = [coach("Gunther Metz", uid: Person.noID, block: 0x76_dc61_3358, stars: [5, 5, 0, 0, 0, 0, 0, 0, 0]),
                    coach("Daniel Lay", uid: Person.noID, block: 0x76_dc61_3758, stars: [0, 0, 5, 5, 0, 0, 0, 0, 0])]
        db.gameDate = GameDate.checked(year: 2026, dayOfYear: 194)
        return AnalysisSession(db: db, club: ChosenClub(team: 1, name: Self.club), display: DisplayOptions(reveal: .numbers, showHidden: true))
    }

    func testTheStaffOverviewKeepsThemApart() {
        let overview = StaffOverview(session: session())
        let rows = overview.rows.filter { $0.person != nil && !$0.id.hasPrefix("area|") }
        XCTAssertEqual(rows.compactMap { $0.person?.name }.sorted(), ["Daniel Lay", "Gunther Metz"])
        XCTAssertEqual(Set(overview.rows.map(\.id)).count, overview.rows.count, "a row each, with an id of its own")
        // Counted together under one uid, they'd be one coach best in four areas.
        XCTAssertNil(overview.coachNote)
        XCTAssertEqual(overview.areas.prefix(4).map(\.coach), ["Gunther Metz", "Gunther Metz", "Daniel Lay", "Daniel Lay"])
    }

    /// The Dashboard lists its prospects by id, and two without an ID are still two.
    func testTheDashboardsProspectsAreEachTheirOwn() {
        let session = session()
        for (offset, player) in session.db.players.enumerated() {
            player.index = UInt32(300 + offset)
            player.ca = 100
            player.pa = 160
            player.age = offset < 2 ? 18 : 26
            if offset < 2 { player.uid = Person.noID }
        }
        let prospects = ClubDashboard(session: session).prospects
        XCTAssertEqual(prospects.count, 2)
        XCTAssertEqual(Set(prospects.map(\.id)).count, 2, "an id each")
    }

    /// The Squad planner keeps each line's picks out of the next line's, and newcomers without an ID are each their own.
    func testTheSquadPlannerPicksEachNewcomerOnce() {
        let session = session()
        let lines = [2, 1].map { priority -> SquadPlanner.Line in
            let line = SquadPlanner.Line(group: SquadPlanner.groups[1])
            line.priority = priority
            line.wantCA = 100
            return line
        }
        XCTAssertEqual(lines[0].group.name, "Centre-back")
        session.db.players += (0..<5).map { offset in
            let player = Player()
            player.uid = Person.noID
            player.block = 0x76_dc66_0000 + Int64(offset) * 0x400
            player.index = UInt32(400 + offset)
            player.commonName = "Newcomer \(offset + 1)"
            player.age = 22
            player.ca = 130 - offset
            player.pa = 150
            player.pos[3] = 20
            player.prepare()
            return player
        }
        let picks = SquadPlanner.suggest(session, lines: lines, budget: 0, wages: 0, includeLoans: false).picks
        XCTAssertEqual(picks.filter { $0.line === lines[0] }.map(\.player.name), ["Newcomer 1", "Newcomer 2", "Newcomer 3"])
        XCTAssertEqual(picks.filter { $0.line === lines[1] }.map(\.player.name), ["Newcomer 4", "Newcomer 5"])
    }

    /// The list's Unique ID column, which exports carry, leaves the placeholder out: empty, which an export leaves blank and
    /// the list shows as it shows any cell without a value.
    func testTheirUniqueIDIsEmpty() throws {
        let column = try XCTUnwrap(Columns.forPlayers().first { $0.name == "Unique ID" })
        let players = session().db.players
        players[0].uid = Person.noID
        XCTAssertEqual(column.get(players[0]), .empty)
        XCTAssertEqual(column.cell(players[0], reveal: .exact).text, "—")
        XCTAssertEqual(column.get(players[1]), .int(2))
    }

    func testFMStarshipsRecordOfTheSquadKeepsNoPlaceholder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("NoIDTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = DevelopmentStore(directory: folder)
        let db = session().db
        for (offset, player) in db.players.enumerated() {
            player.ca = 120
            player.pa = 150
            if offset < 2 { player.uid = Person.noID }
        }
        store.save(db: db, club: Self.club)
        let saved = try XCTUnwrap(store.load(db: db, club: Self.club).first)
        XCTAssertEqual(saved.players.count, 9)
        XCTAssertNil(saved.players[Person.noID])

        // One an older version wrote, holding one of them under the placeholder, gives nobody for it.
        let url = store.path(db: db, club: Self.club)
        var older = saved
        older.players[Person.noID] = DevelopmentStore.Row(name: "Newgen", ca: 90, pa: 150)
        try JSONEncoder().encode([older]).write(to: url)
        XCTAssertNil(store.load(db: db, club: Self.club).first?.players[Person.noID])
    }
}
