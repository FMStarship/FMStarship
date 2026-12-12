@testable import FMStarshipUI
import StarshipAnalysis
import StarshipCore
import XCTest

/// The squad overview and the best eleven start from the user's tactic in FM. A read of the live game can miss the tactic while
/// everything else is there, as the first read of a new Barcelona save did, and then they say so instead of asking for the
/// live game.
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
        XCTAssertNil(BestEleven(session: session), "no best eleven without the tactic")
        let missing = TacticScreenMissing.of(session)
        XCTAssertEqual(missing, .tactic)
        for screen in ["The squad overview", "The best eleven"] {
            XCTAssertEqual(missing.title(screen), "FM Starship couldn't find your tactic")
            XCTAssertEqual(missing.detail(screen), "\(screen) starts from your tactic in FM, and this read of your save didn't find it. "
                           + "Press Load Save to read it again.")
        }
        for text in [missing.title("The best eleven"), missing.detail("The best eleven"), missing.line] {
            XCTAssertNil(text.range(of: "live game"), text)
            XCTAssertNil(text.range(of: "running"), text)
        }
        XCTAssertTrue(missing.line.hasSuffix("Press Load Save to read it again."))
    }

    /// Before Load Save, with a snapshot, or once FM has closed, there are no rules to ask, so it's still the live game they
    /// need, in today's words.
    func testWithoutTheLiveGameTheyAskForIt() {
        XCTAssertEqual(TacticScreenMissing.of(nil), .liveGame)
        XCTAssertEqual(TacticScreenMissing.of(session(withTactic: false)), .liveGame)
        let missing = TacticScreenMissing.liveGame
        XCTAssertEqual(missing.title("The squad overview"), "The squad overview needs the live game")
        XCTAssertEqual(missing.title("The best eleven"), "The best eleven needs the live game")
        XCTAssertEqual(missing.detail("The best eleven"), "Press Load Save with Football Manager running.")
        XCTAssertEqual(missing.line, "Needs the live game. Start FM from here and press Load Save.")
    }

    func testATacticThatWasReadIsntMissing() {
        GameRules.engine = Engine()
        XCTAssertEqual(TacticScreenMissing.of(session(withTactic: true)), .liveGame)
    }
}
