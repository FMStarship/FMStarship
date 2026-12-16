@testable import FMStarshipUI
import StarshipAnalysis
import StarshipCore
import StarshipSearch
import XCTest

/// The squad overview and the best eleven start from the user's tactic in FM. A read of the live game can miss the tactic while
/// everything else is there, as the first read of a new Barcelona save did, and then they say so instead of asking for the
/// live game.
@MainActor
final class TacticScreenMissingTests: XCTestCase {
    /// FM's rules, answering nothing: the overview only needs them to be there.
    private final class Engine: GameRulesEngine, PositionalRoleEngine {
        var supportsInjuryDays: Bool { false }
        func interest(player: Player, team: Int64) -> (transfer: JoinInterest, loan: JoinInterest)? { nil }
        func staffInterest(staff: Staff, team: Int64, level: Int) -> Bool? { nil }
        func preferredJob(staff: Staff) -> Int? { nil }
        func jobPreferences(staff: Staff) -> [UInt8]? { nil }
        func roleRows(player: Player, team: Int64) -> [RoleRow]? { nil }
        func roleRows(player: Player, position: Int, team: Int64) -> [RoleRow]? { nil }
        func seasonStats(player: Player, season: Int) -> SeasonStats? { nil }
        func form(player: Player) -> String? { nil }
        func injuryReturnDays(player: Player) -> Int? { nil }
    }

    private static let team: Int64 = 1
    private static let compatibility = " If it keeps happening, see Help > Compatibility."

    override func tearDown() {
        GameRules.engine = nil
        super.tearDown()
    }

    /// Barcelona's squad, with its tactic in FM, another team's, or none.
    private func database(club: String = "Barcelona", tacticFor team: Int64? = nil) -> Database {
        let db = Database()
        db.players = (1...11).map { uid in
            let player = Player()
            player.uid = UInt32(uid)
            player.block = Int64(uid)
            player.index = UInt32(uid)
            player.club = club
            player.clubFull = club
            player.squad = "First team"
            return player
        }
        db.humanClubs = [(team: Self.team, name: club, manager: 500)]
        if let team { db.tactics[team] = Tactic(slots: []) }
        db.gameDate = GameDate.checked(year: 2026, dayOfYear: 194)
        return db
    }

    private func session(withTactic: Bool, team: Int64 = TacticScreenMissingTests.team) -> AnalysisSession {
        AnalysisSession(db: database(tacticFor: withTactic ? team : nil), club: ChosenClub(team: team, name: "Barcelona"),
                        display: DisplayOptions(reveal: .numbers, showHidden: true))
    }

    func testALiveReadWithoutTheTacticSaysSo() {
        GameRules.engine = Engine()
        let session = session(withTactic: false)
        XCTAssertNil(SquadOverview(session: session), "no overview without the tactic")
        XCTAssertNil(BestEleven(session: session), "no best eleven without the tactic")
        let missing = TacticScreenMissing.of(session)
        XCTAssertEqual(missing, .tactic)
        for screen in ["The squad overview", "The best eleven"] {
            XCTAssertEqual(missing.title(screen), "FM Starship couldn't find your tactic")
            XCTAssertEqual(missing.detail(screen), "\(screen) starts from your tactic in FM, and this read of your save didn't find it. "
                           + "Press Load Save to read it again." + Self.compatibility)
        }
        for text in [missing.title("The best eleven"), missing.detail("The best eleven"), missing.line] {
            XCTAssertNil(text.range(of: "live game"), text)
            XCTAssertNil(text.range(of: "running"), text)
        }
        XCTAssertTrue(missing.line.hasSuffix("Press Load Save to read it again." + Self.compatibility))
    }

    /// FM's tactics are by team: one the read found for another team isn't the user's.
    func testAnotherTeamsTacticIsntTheirs() {
        GameRules.engine = Engine()
        let db = database(tacticFor: 2)
        let session = AnalysisSession(db: db, club: ChosenClub(team: Self.team, name: "Barcelona"), display: DisplayOptions(reveal: .numbers, showHidden: true))
        XCTAssertEqual(TacticScreenMissing.of(session), .tactic)
    }

    /// Before Load Save, with a snapshot, or once FM has closed, there are no rules to ask, so it's still the live game they
    /// need, in today's words. So it is without a club FM's rules can be asked about.
    func testWithoutTheLiveGameTheyAskForIt() {
        GameRules.engine = nil
        XCTAssertEqual(TacticScreenMissing.of(nil), .liveGame)
        XCTAssertEqual(TacticScreenMissing.of(session(withTactic: false)), .liveGame)
        XCTAssertEqual(TacticScreenMissing.of(session(withTactic: true)), .liveGame)
        let missing = TacticScreenMissing.liveGame
        XCTAssertEqual(missing.title("The squad overview"), "The squad overview needs the live game")
        XCTAssertEqual(missing.title("The best eleven"), "The best eleven needs the live game")
        XCTAssertEqual(missing.detail("The best eleven"), "Press Load Save with Football Manager running.")
        XCTAssertEqual(missing.line, "Needs the live game. Start FM from here and press Load Save.")

        GameRules.engine = Engine()
        XCTAssertEqual(TacticScreenMissing.of(session(withTactic: false, team: 0)), .liveGame)
    }

    /// With the live game and the tactic both there, the only way to have nothing is to have stopped it, or not yet run it:
    /// that's no reason to ask for FM.
    func testAStoppedOverviewDoesntAskForTheLiveGame() {
        GameRules.engine = Engine()
        let missing = TacticScreenMissing.of(session(withTactic: true))
        XCTAssertEqual(missing, .notWorkedOut)
        XCTAssertEqual(missing.title("The squad overview"), "The squad overview wasn't worked out")
        for text in [missing.title("The squad overview"), missing.detail("The squad overview"), missing.line] {
            XCTAssertNil(text.range(of: "live game"), text)
            XCTAssertNil(text.range(of: "running"), text)
            XCTAssertNil(text.range(of: "tactic"), text)
        }
    }

    private func waitUntil(_ done: () -> Bool) {
        let deadline = Date().addingTimeInterval(10)
        while !done(), Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    /// A save whose tactic was found, then one whose tactic wasn't: the overview is the second save's, which is none, and not
    /// the first one's still on screen.
    func testANewReadDoesntKeepTheLastOnesOverview() {
        let saved = Settings.current
        defer { Settings.current = saved }
        Settings.current = Settings()
        let model = AppModel()
        // Stands in for the squad overview: there for Barcelona's save, and none for Girona's.
        let state = OverviewState(model: model, preparing: "") { session in
            session.club.name == "Barcelona" ? StaffOverview(session: session) : nil
        }
        model.install(NewData(database(club: "Barcelona")))
        state.appeared()
        waitUntil { !state.job.running }
        XCTAssertNotNil(state.job.output)

        model.install(NewData(database(club: "Girona")))
        state.appeared()
        waitUntil { !state.job.running }
        XCTAssertNil(state.job.output, "not Barcelona's")
    }
}
