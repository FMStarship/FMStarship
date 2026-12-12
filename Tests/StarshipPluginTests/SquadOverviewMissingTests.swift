@testable import FMStarshipUI
import StarshipAnalysis
import StarshipCore
import XCTest

/// The squad overview starts from the user's tactic in FM. A read of the live game can miss the tactic while everything else
/// is there, as the first read of a new Barcelona save did, and then the overview says so instead of asking for the live game.
final class SquadOverviewMissingTests: XCTestCase {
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

    override func tearDown() {
        GameRules.engine = nil
        super.tearDown()
    }

    /// Barcelona's squad, with its tactic in FM or without it.
    private func session(withTactic: Bool) -> AnalysisSession {
        let db = Database()
        db.players = (1...11).map { uid in
            let player = Player()
            player.uid = UInt32(uid)
            player.block = Int64(uid)
            player.club = "Barcelona"
            player.clubFull = "Barcelona"
            player.squad = "First team"
            return player
        }
        db.humanClubs = [(team: Self.team, name: "Barcelona", manager: 500)]
        if withTactic { db.tactics[Self.team] = Tactic(slots: []) }
        db.gameDate = GameDate.checked(year: 2026, dayOfYear: 194)
        return AnalysisSession(db: db, club: ChosenClub(team: Self.team, name: "Barcelona"), display: DisplayOptions(reveal: .numbers, showHidden: true))
    }

    func testALiveReadWithoutTheTacticSaysSo() {
        GameRules.engine = Engine()
        let session = session(withTactic: false)
        XCTAssertNil(SquadOverview(session: session), "no overview without the tactic")
        let missing = SquadOverviewMissing.of(session)
        XCTAssertEqual(missing, .tactic)
        XCTAssertEqual(missing.title, "FM Starship couldn't find your tactic")
        for text in [missing.title, missing.detail, missing.line] {
            XCTAssertNil(text.range(of: "live game"), text)
            XCTAssertNil(text.range(of: "running"), text)
        }
        XCTAssertTrue(missing.detail.hasSuffix("Press Load Save to read it again."))
        XCTAssertTrue(missing.line.hasSuffix("Press Load Save to read it again."))
    }

    /// Before Load Save, with a snapshot, or once FM has closed, there are no rules to ask, so it's still the live game it needs.
    func testWithoutTheLiveGameItAsksForIt() {
        XCTAssertEqual(SquadOverviewMissing.of(nil), .liveGame)
        XCTAssertEqual(SquadOverviewMissing.of(session(withTactic: false)), .liveGame)
        XCTAssertEqual(SquadOverviewMissing.liveGame.title, "The squad overview needs the live game")
        XCTAssertEqual(SquadOverviewMissing.liveGame.detail, "Press Load Save with Football Manager running.")
        XCTAssertEqual(SquadOverviewMissing.liveGame.line, "Needs the live game. Start FM from here and press Load Save.")
    }

    func testATacticThatWasReadIsntMissing() {
        GameRules.engine = Engine()
        XCTAssertEqual(SquadOverviewMissing.of(session(withTactic: true)), .liveGame)
    }
}
