@testable import StarshipCore
import XCTest

/// The ids player_stats asks FM's stat function for, and how a player's line is made from FM's answers by id.
final class PlayerStatIDsTests: XCTestCase {
    /// As checked on 27.2.0: a change here has to be one that was meant, and checked again.
    func testTheIDsAreThoseCheckedOn27_2_0() {
        let checked: [PlayerStat: (UInt64, UInt64?, Double)] = [
            .headersAttempted: (8, 100, 1), .headersWon: (9, 101, 1), .headersWonPercent: (124, nil, 1),
            .passesAttempted: (4, 96, 1), .passesCompleted: (5, 97, 1), .passCompletion: (122, nil, 1),
            .progressivePasses: (50, 148, 1), .keyPasses: (27, 111, 1), .clearCutChances: (31, 110, 1),
            .tacklesAttempted: (6, nil, 1), .tacklesCompleted: (7, 99, 1), .tackleCompletion: (123, nil, 1),
            .interceptions: (30, 112, 1), .dribbles: (10, 102, 1), .shots: (13, 103, 1), .shotsOnTarget: (14, 104, 1),
            .shotsOnTargetPercent: (121, nil, 1), .distance: (23, 113, 1), .possessionLost: (34, 116, 1), .possessionWon: (35, 117, 1),
            .expectedAssists: (37, 119, 0.01), .clearances: (38, 139, 1), .blocks: (32, 114, 1), .foulsMade: (11, nil, 1),
            .foulsAgainst: (12, nil, 1),
        ]
        XCTAssertEqual(RulesEngine.playerStatIDs.count, checked.count)
        for (stat, ids) in checked {
            let found = RulesEngine.playerStatIDs[stat]
            XCTAssertEqual(found?.total, ids.0, stat.name)
            XCTAssertEqual(found?.per90, ids.1, stat.name)
            XCTAssertEqual(found?.scale, ids.2, stat.name)
        }
    }

    func testEveryStatHasItsOwnIDs() {
        XCTAssertEqual(Set(RulesEngine.playerStatIDs.keys), Set(PlayerStat.allCases))
        let totals = RulesEngine.playerStatIDs.values.map(\.total)
        let per90s = RulesEngine.playerStatIDs.values.compactMap(\.per90)
        XCTAssertEqual(Set(totals).count, totals.count, "no two stats share an id")
        XCTAssertEqual(Set(per90s).count, per90s.count, "no two per-90 figures share an id")
        XCTAssertTrue(Set(totals).isDisjoint(with: per90s))
        XCTAssertTrue((totals + per90s).allSatisfy { $0 <= 160 }, "FM27 keeps 161 stats")
        // The percentages have no per 90, and FM's player stats show none for tackles attempted and the fouls.
        let worked: Set<PlayerStat> = [.tacklesAttempted, .foulsMade, .foulsAgainst]
        for stat in PlayerStat.allCases {
            XCTAssertEqual(RulesEngine.playerStatIDs[stat]?.per90 == nil, stat.isPercentage || worked.contains(stat), stat.name)
        }
    }

    /// FM's answers by id, each a value no other id has, so an id taken for another shows: 450 minutes at FM27's 82, and
    /// 999 at 74, the minutes' id before FM27 moved it.
    private static func answers() -> [UInt64: Double] {
        var raw: [UInt64: Double] = [82: 450, 74: 999]
        for (index, ids) in RulesEngine.playerStatIDs.sorted(by: { $0.value.total < $1.value.total }).enumerated() {
            raw[ids.value.total] = Double(10 * (index + 1))
            if let per90 = ids.value.per90 { raw[per90] = Double(index + 1) + 0.5 }
        }
        // FM's per-90 ids for tackles attempted and the fouls, which aren't used.
        for unused: UInt64 in [98, 145, 146] { raw[unused] = 777 }
        return raw
    }

    private static func line(goalkeeper: Bool = false) throws -> PlayerStatLine {
        let player = Player()
        if goalkeeper { player.pos[0] = 20 }
        let raw = answers()
        return try RulesEngine.playerStatLine(player: player, stats: PlayerStat.allCases) { id in raw[id] ?? -1 }
    }

    func testALineTakesEachStatFromItsOwnID() throws {
        let line = try Self.line()
        let raw = Self.answers()
        XCTAssertEqual(line.minutes, 450)
        for stat in PlayerStat.allCases {
            guard let ids = RulesEngine.playerStatIDs[stat], let total = raw[ids.total] else { return XCTFail(stat.name) }
            XCTAssertEqual(line.totals[stat], total * ids.scale, stat.name)
            if stat.isPercentage {
                XCTAssertNil(line.per90[stat], stat.name)
            } else if let per90 = ids.per90 {
                XCTAssertEqual(line.per90[stat], raw[per90], stat.name)
            } else {
                XCTAssertEqual(line.per90[stat] ?? 0, total * 90 / 450, accuracy: 0.000_001, stat.name)
            }
        }
        // Spelled out for the ones easiest to get wrong.
        XCTAssertEqual(line.per90[.keyPasses], raw[111])
        XCTAssertEqual(line.per90[.clearCutChances], raw[110])
        XCTAssertEqual(line.totals[.expectedAssists] ?? 0, (raw[37] ?? 0) / 100, accuracy: 0.000_001, "FM keeps xA in hundredths")
        XCTAssertEqual(line.per90[.expectedAssists], raw[119], "FM's per-90 xA isn't")
    }

    func testAGoalkeepersLineHasNoOutfieldOnlyStats() throws {
        let line = try Self.line(goalkeeper: true)
        for stat in PlayerStat.allCases {
            XCTAssertEqual(line.totals[stat] == nil, stat.outfieldOnly, stat.name)
            XCTAssertEqual(line.per90[stat] == nil, stat.outfieldOnly || stat.isPercentage, stat.name)
        }
    }

    /// Minutes that aren't a whole number of anything FM gives are refused, not made into an Int.
    func testMinutesFMCantGiveAreRefused() {
        XCTAssertThrowsError(try RulesEngine.playerStatLine(player: Player(), stats: PlayerStat.allCases) { $0 == 82 ? .nan : 1 })
    }
}
