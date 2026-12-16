import StarshipCore
@testable import StarshipMCP
import StarshipSearch
import XCTest

/// Players' performance stats from FM's own stats: per 90 as FM gives it, or worked out where FM's player stats show none,
/// the ranking, and nothing standing in for a figure FM didn't give.
final class PlayerStatsToolTests: XCTestCase {
    override func tearDown() {
        GameRules.engine = nil
        super.tearDown()
    }

    private static func rows(_ answer: JSON) -> [Int: [String: JSON]] {
        Dictionary(uniqueKeysWithValues: answer.rowsByName.compactMap { row in row["uid"]?.int.map { ($0, row) } })
    }

    private static func uids(_ answer: JSON) -> [Int] { answer.rowsByName.compactMap { $0["uid"]?.int } }

    func testTheFirstTeamPer90InAllCompetitionsByMinutes() throws {
        let answer = try Harness().answer("player_stats")
        XCTAssertEqual(answer["club"], .string(World.club))
        XCTAssertEqual(answer["squad"], "First team")
        XCTAssertEqual(answer["competition"], "all")
        XCTAssertEqual(answer["figures"], "per 90 minutes")
        XCTAssertEqual(answer["order"], "Minutes, highest first")
        XCTAssertEqual(answer["players"], 12)
        XCTAssertTrue(answer["note"]?.string?.contains("total × 90 / minutes") ?? false)
        // Equal minutes keep FM's squad order.
        XCTAssertEqual(Array(Self.uids(answer).prefix(4)), [1, 9, 10, 11])
        XCTAssertEqual(Array(answer.columnNames.prefix(5)), ["uid", "Name", "Position", "Minutes", "Aerial challenges attempted per 90"])
        let nine = try XCTUnwrap(Self.rows(answer)[9])
        XCTAssertEqual(nine["Minutes"], 450, "league and cup together")
        XCTAssertEqual(nine["Passes completed per 90"], 40)
        XCTAssertEqual(nine["Pass completion %"], 80)
        XCTAssertEqual(nine["Headers won %"], 66.67)
        XCTAssertEqual(nine["Expected assists per 90"], 0.2)
        XCTAssertEqual(Self.rows(answer)[10]?["Distance covered (km) per 90"], 23.2)
    }

    func testTotalsAndEachCompetitionApart() throws {
        let harness = Harness()
        let league = Self.rows(try harness.answer("player_stats", ["competition": "league", "per_90": false]))
        XCTAssertEqual(league[9]?["Minutes"], 360)
        XCTAssertEqual(league[9]?["Passes completed"], 160)
        XCTAssertEqual(league[9]?["Distance covered (km)"], 46.4)
        XCTAssertEqual(league[9]?["Pass completion %"], 80, "a percentage is the same either way")
        let cup = Self.rows(try harness.answer("player_stats", ["competition": "cup", "per_90": false]))
        XCTAssertEqual(cup[9]?["Minutes"], 90)
        XCTAssertEqual(cup[9]?["Passes completed"], 40)
        XCTAssertEqual(cup[10]?["Minutes"], 0)
    }

    /// FM's player stats show no per-90 figure of tackles attempted or fouls, so those are the total × 90 / minutes.
    func testAPer90FMHasNoFigureForIsTheTotalOverNinetyMinutes() throws {
        let harness = Harness()
        let per90 = Self.rows(try harness.answer("player_stats", ["competition": "league", "stats": ["Tackles attempted", "Fouls made"]]))
        let totals = Self.rows(try harness.answer("player_stats", ["competition": "league", "per_90": false,
                                                                     "stats": ["Tackles attempted", "Fouls made"]]))
        XCTAssertEqual(totals[9]?["Tackles attempted"], 16)
        XCTAssertEqual(per90[9]?["Tackles attempted per 90"], 4, "16 in 360 minutes")
        XCTAssertEqual(totals[11]?["Fouls made"], 4)
        XCTAssertEqual(per90[11]?["Fouls made per 90"], 8, "4 in 45 minutes")
    }

    /// FM gives no distance per 90 under 90 minutes, so there's none, not one worked out and not 0.
    func testNoDistancePer90UnderNinetyMinutes() throws {
        let harness = Harness()
        let per90 = Self.rows(try harness.answer("player_stats", ["stats": ["Distance covered (km)"]]))
        XCTAssertEqual(per90[11]?["Minutes"], 45)
        XCTAssertEqual(per90[11]?["Distance covered (km) per 90"], .null)
        let totals = Self.rows(try harness.answer("player_stats", ["stats": ["Distance covered (km)"], "per_90": false]))
        XCTAssertEqual(totals[11]?["Distance covered (km)"], 23.2)
    }

    func testAPlayerWithNoMinutesHasNoStatsNotZeros() throws {
        let two = try XCTUnwrap(Self.rows(try Harness().answer("player_stats"))[2])
        XCTAssertEqual(two["Minutes"], 0)
        for stat in PlayerStat.allCases { XCTAssertEqual(two[stat.isPercentage ? stat.name : stat.name + " per 90"], .null, stat.name) }
    }

    func testSortRanksByTheFigureShownWithNoFigureLast() throws {
        let harness = Harness()
        let per90 = try harness.answer("player_stats", ["sort": "Passes completed"])
        XCTAssertEqual(per90["order"], "Passes completed, highest first")
        XCTAssertEqual(Array(Self.uids(per90).prefix(5)), [11, 10, 1, 9, 2])
        let totals = try harness.answer("player_stats", ["sort": "Passes completed", "per_90": false])
        XCTAssertEqual(Array(Self.uids(totals).prefix(4)), [10, 1, 9, 11])
        let lowest = try harness.answer("player_stats", ["sort": "passes completed per 90", "descending": false])
        XCTAssertEqual(Array(Self.uids(lowest).prefix(5)), [1, 9, 10, 11, 2], "no figure is last either way")
        let byName = try harness.answer("player_stats", ["sort": "Name", "limit": 2])
        XCTAssertEqual(byName.rowsByName.map { $0["Name"] }, ["First 1", "First 10"])
        XCTAssertEqual(byName["shown"], 2)
    }

    func testTheSortedStatIsShownEvenWhenNotAskedFor() throws {
        let answer = try Harness().answer("player_stats", ["stats": ["Shots"], "sort": "Key passes"])
        XCTAssertEqual(answer.columnNames, ["uid", "Name", "Position", "Minutes", "Shots per 90", "Key passes per 90"])
        XCTAssertEqual(Self.uids(answer).first, 11)
    }

    func testMinutesMinIsForTheCompetitionAsked() throws {
        let harness = Harness()
        let all = try harness.answer("player_stats", ["minutes_min": 100])
        XCTAssertEqual(all["players"], 3)
        XCTAssertEqual(Set(Self.uids(all)), [1, 9, 10])
        let cup = try harness.answer("player_stats", ["minutes_min": 1, "competition": "cup"])
        XCTAssertEqual(Self.uids(cup), [9])
    }

    /// A stats call that fails mustn't read as no minutes or a 0.
    func testACompetitionFMDoesntAnswerForSaysNotAvailable() throws {
        let harness = Harness()
        let engine = try XCTUnwrap(harness.source.engine as? FakeEngine)
        engine.failingScopes = [RulesEngine.cup]
        let cup = try harness.answer("player_stats", ["competition": "cup", "minutes_min": 1])
        XCTAssertEqual(cup["players"], 12, "minutes_min can't leave out a player whose minutes aren't known")
        XCTAssertTrue(cup["not_available"]?.string?.contains("12 of these players") ?? false)
        let nine = try XCTUnwrap(Self.rows(cup)[9])
        XCTAssertEqual(nine["Minutes"], "not available")
        XCTAssertEqual(nine["Passes completed per 90"], "not available")
        XCTAssertNil(try harness.answer("player_stats", ["competition": "league"])["not_available"])

        let performance = try XCTUnwrap(try harness.answer("person", ["uid": 9])["Performance stats"])
        XCTAssertEqual(performance["Cup"], "not available")
        XCTAssertEqual(performance["League"]?["Minutes"], 360)
    }

    /// Only the stats checked against FM: any other is refused, never guessed at.
    func testStatsNotCheckedAreRefused() throws {
        let harness = Harness()
        for name in ["Pressures", "Expected goals", "Crosses completed", "Tackles won"] {
            let refusal = try harness.refusal("player_stats", ["stats": [.string(name)]])
            XCTAssertTrue(refusal.contains("isn't one of the stats FM Starship has checked"), refusal)
            XCTAssertTrue(refusal.contains("Tackles completed"), refusal)
        }
        XCTAssertTrue(try harness.refusal("player_stats", ["sort": "Expected goals"]).contains("sort must be"))
        let names = try harness.answer("player_stats", ["per_90": false]).columnNames
        XCTAssertEqual(Array(names.dropFirst(4)), PlayerStat.allCases.map(\.name))
    }

    /// FM keeps a goalkeeper's saves and penalties in the stats it keeps outfield players' headers, tackles, clearances and
    /// blocks in, so he has none of those.
    func testAGoalkeeperHasNoOutfieldOnlyStats() throws {
        let harness = Harness()
        harness.source.database.players.first { $0.uid == 1 }?.pos[0] = 20
        let rows = Self.rows(try harness.answer("player_stats", ["per_90": false]))
        let keeper = try XCTUnwrap(rows[1])
        for stat in PlayerStat.allCases where stat.outfieldOnly { XCTAssertEqual(keeper[stat.name], .null, stat.name) }
        XCTAssertEqual(keeper["Passes completed"], 200)
        XCTAssertEqual(rows[9]?["Headers won"], 20, "an outfield player keeps them")
        let person = try XCTUnwrap(try harness.answer("person", ["uid": 1])["Performance stats"]?["League"])
        XCTAssertNil(person["Totals"]?["Clearances"])
        XCTAssertEqual(person["Totals"]?["Passes completed"], 200)
    }

    /// Every club in the league from its nation, not a league of the same name abroad.
    func testWholeLeagueRanksEveryClubInIt() throws {
        let harness = Harness()
        // A league of the same name abroad, and a club from another nation in this league, as Monaco is in Ligue 1.
        let abroad = World.player(40, name: "Abroad Player", age: 25, ca: 140, pa: 150, at: "Abroad FC")
        (abroad.clubNation, abroad.leagueObject) = ("Elsewhere", 0x6000)
        let border = World.player(41, name: "Border Player", age: 25, ca: 140, pa: 150, at: "Border FC")
        border.clubNation = "Elsewhere"
        harness.source.database.players += [abroad, border]
        let answer = try harness.answer("player_stats", ["whole_league": true])
        XCTAssertEqual(answer["league"], "Mock League")
        XCTAssertEqual(answer["clubs"], 3)
        XCTAssertNil(answer["club"])
        XCTAssertEqual(answer["players"], 25)
        XCTAssertTrue(answer.columnNames.contains("Club"))
        let rows = Self.rows(try harness.answer("player_stats", ["whole_league": true, "limit": 100]))
        XCTAssertEqual(rows[21]?["Club"], .string(World.rivals))
        XCTAssertEqual(rows[21]?["Minutes"], 0)
        XCTAssertEqual(rows[41]?["Club"], "Border FC", "in the league, whatever the club's nation")
        XCTAssertNil(rows[40], "another league of the same name")
        XCTAssertNil(rows[12], "the U19 isn't the first team")
        XCTAssertTrue(try harness.refusal("player_stats", ["whole_league": true, "squad": "Youth"]).contains("No squad is called Youth"))
    }

    /// A league's ranking asks FM about 3,000 players at most.
    func testALeagueTooBigToRankIsRefused() throws {
        let harness = Harness()
        harness.source.database.players += (1...2_976).map { World.player(UInt32(1_000 + $0), name: "Extra \($0)", age: 22, ca: 140, pa: 150, at: World.rivals) }
        XCTAssertEqual(try harness.answer("player_stats", ["whole_league": true, "minutes_min": 1])["players"], 4, "3,000 players is allowed")
        harness.source.database.players.append(World.player(5_000, name: "One More", age: 22, ca: 140, pa: 150, at: World.rivals))
        let refusal = try harness.refusal("player_stats", ["whole_league": true])
        XCTAssertTrue(refusal.contains("That's 3001 players"), refusal)
        XCTAssertTrue(refusal.contains("asks FM about 3000 at most"), refusal)
    }

    /// FM's stats are for the club he plays for now, so a loanee is listed there, in his squad there.
    func testALoaneeIsListedAtTheClubHePlaysForNow() throws {
        let harness = Harness()
        let players = harness.source.database.players
        let lent = try XCTUnwrap(players.first { $0.uid == 10 })
        (lent.loanClub, lent.loanClubFull, lent.loanSquad) = (World.rivals, World.rivals, "First team")
        let abroad = try XCTUnwrap(players.first { $0.uid == 11 })
        (abroad.loanClub, abroad.loanClubFull, abroad.loanSquad) = ("Abroad FC", "Abroad FC", "First team")
        let borrowed = try XCTUnwrap(players.first { $0.uid == 22 })
        (borrowed.loanClub, borrowed.loanClubFull, borrowed.loanSquad) = (World.club, World.club, "First team")
        let youth = try XCTUnwrap(players.first { $0.uid == 23 })
        (youth.loanClub, youth.loanClubFull, youth.loanSquad) = (World.club, World.club, "U19")

        let first = Self.uids(try harness.answer("player_stats", ["sort": "Name", "limit": 100]))
        XCTAssertTrue(first.contains(22))
        XCTAssertFalse(first.contains(23), "in the U19 here")
        XCTAssertFalse(first.contains(10) || first.contains(11), "their stats are their loan clubs'")
        XCTAssertEqual(Self.uids(try harness.answer("player_stats", ["squad": "U19", "limit": 100])).sorted(), [12, 23])
        let rivals = Self.uids(try harness.answer("player_stats", ["club": .string(World.rivals), "limit": 100]))
        XCTAssertTrue(rivals.contains(10))
        XCTAssertFalse(rivals.contains(22))

        let out = try harness.answer("player_stats", ["squad": "On loan", "limit": 100])
        XCTAssertEqual(Set(Self.uids(out)), [10, 11])
        XCTAssertEqual(Self.rows(out)[11]?["Club"], "Abroad FC")
        let league = Self.uids(try harness.answer("player_stats", ["whole_league": true, "limit": 100]))
        XCTAssertTrue(league.contains(10) && league.contains(22))
        XCTAssertFalse(league.contains(11), "he plays abroad")
    }

    /// With no squad from his loan club, a loanee is in the squad his own club has him in.
    func testALoaneeWithNoSquadThereKeepsHisOwn() throws {
        let harness = Harness()
        let players = harness.source.database.players
        let senior = try XCTUnwrap(players.first { $0.uid == 24 })
        (senior.loanClub, senior.loanClubFull) = (World.club, World.club)
        let junior = try XCTUnwrap(players.first { $0.uid == 25 })
        (junior.loanClub, junior.loanClubFull, junior.squad) = (World.club, World.club, "U19")
        let first = Self.uids(try harness.answer("player_stats", ["limit": 100]))
        XCTAssertTrue(first.contains(24))
        XCTAssertFalse(first.contains(25))
        XCTAssertTrue(Self.uids(try harness.answer("player_stats", ["squad": "U19", "limit": 100])).contains(25))
    }

    /// A 0 FM gives beside a total of 0 is a figure, not one FM left out.
    func testAZeroTotalHasAZeroPer90() throws {
        let harness = Harness()
        let ten = try XCTUnwrap(Self.rows(try harness.answer("player_stats", ["stats": ["Blocks"]]))[10])
        XCTAssertEqual(ten["Minutes"], 450)
        XCTAssertEqual(ten["Blocks per 90"], 0)
        XCTAssertEqual(Self.rows(try harness.answer("player_stats", ["stats": ["Blocks"], "per_90": false]))[10]?["Blocks"], 0)
        XCTAssertEqual(try harness.answer("person", ["uid": 10])["Performance stats"]?["League"]?["Per 90"]?["Blocks"], 0)
    }

    func testPersonGivesEachCompetitionHesPlayedInTotalsAndPer90() throws {
        let harness = Harness()
        let text = try XCTUnwrap(harness.toolbox.call("person", arguments: ["uid": 9])).text
        let order = ["\"Season stats by competition\"", "\"Performance stats\"", "\"Technical\""].map { text.range(of: $0)?.lowerBound }
        XCTAssertFalse(order.contains(nil))
        XCTAssertEqual(order.compactMap { $0 }, order.compactMap { $0 }.sorted())
        let performance = try XCTUnwrap(try harness.answer("person", ["uid": 9])["Performance stats"])
        guard case .object(let pairs) = performance else { return XCTFail("not an object") }
        XCTAssertEqual(Set(pairs.map(\.0)), ["All competitions", "League", "Cup"], "not the continental, which he hasn't played in")
        let split = try XCTUnwrap(text.components(separatedBy: "\"Performance stats\"").last)
        let competitions = ["\"All competitions\"", "\"League\"", "\"Cup\""].map { split.range(of: $0)?.lowerBound }
        XCTAssertEqual(competitions.compactMap { $0 }, competitions.compactMap { $0 }.sorted())
        let league = try XCTUnwrap(performance["League"])
        XCTAssertEqual(league["Minutes"], 360)
        XCTAssertEqual(league["Totals"]?["Passes completed"], 160)
        XCTAssertEqual(league["Totals"]?["Pass completion %"], 80)
        XCTAssertEqual(league["Per 90"]?["Passes completed"], 40)
        XCTAssertNil(league["Per 90"]?["Pass completion %"], "a percentage has no per 90")
        XCTAssertEqual(performance["All competitions"]?["Minutes"], 450)
        XCTAssertNil(try harness.answer("person", ["uid": 2])["Performance stats"], "he hasn't played")
    }

    func testRulesOffMeansNoStats() throws {
        let harness = Harness(engine: nil)
        XCTAssertTrue(try harness.refusal("player_stats").contains("rules"))
        XCTAssertNil(try harness.answer("person", ["uid": 9])["Performance stats"])
    }

    func testAbilityAndHiddenOffSendNoCAOrPA() throws {
        for (hidden, reveal) in [(false, Reveal.exact), (true, Reveal.hidden)] {
            let harness = Harness(hidden: hidden, reveal: reveal)
            for arguments: JSON in [[:], ["whole_league": true, "squad": "all", "limit": 100]] {
                let answer = try harness.answer("player_stats", arguments)
                XCTAssertTrue(Set(answer.columnNames).isDisjoint(with: ["CA", "PA", "Current ability", "Potential ability"]))
                XCTAssertTrue(try harness.refusal("player_stats", ["sort": "CA"]).contains("sort must be"))
            }
        }
    }

    // MARK: FM's answers to a line

    /// With no minutes FM isn't asked about any stat, a percentage of no attempts is none, and each stat is asked once.
    func testALineAsksFMOnlyWhatItNeeds() {
        var asked: [PlayerStat] = []
        let none = PlayerStatLine.read(minutes: 0, goalkeeper: false, stats: PlayerStat.allCases, total: { asked.append($0); return 1 },
                                       per90: { _ in 1 })
        XCTAssertTrue(asked.isEmpty)
        XCTAssertTrue(none.totals.isEmpty && none.per90.isEmpty)

        let line = PlayerStatLine.read(minutes: 30, goalkeeper: false, stats: [.headersWonPercent, .headersAttempted, .passCompletion, .passesAttempted],
                                       total: { stat in asked.append(stat); return stat == .passesAttempted ? 10 : stat == .passCompletion ? 70 : 0 },
                                       per90: { _ in nil })
        XCTAssertNil(line.totals[.headersWonPercent], "no attempts")
        XCTAssertEqual(line.totals[.passCompletion], 70)
        XCTAssertEqual(line.per90[.passesAttempted], 30, "10 in 30 minutes")
        XCTAssertNil(line.per90[.passCompletion])
        XCTAssertEqual(asked.count, Set(asked).count, "each asked once")
    }
}
