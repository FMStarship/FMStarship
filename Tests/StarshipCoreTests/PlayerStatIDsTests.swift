@testable import StarshipCore
import XCTest

/// Each stat player_stats offers has its ids in FM's stat function, within the 161 FM27 keeps.
final class PlayerStatIDsTests: XCTestCase {
    func testEveryStatHasItsIDs() {
        for stat in PlayerStat.allCases {
            guard let ids = RulesEngine.playerStatIDs[stat] else { return XCTFail("\(stat.name) has no id") }
            XCTAssertLessThanOrEqual(ids.total, 160, stat.name)
            XCTAssertLessThanOrEqual(ids.per90 ?? 0, 160, stat.name)
            if stat.isPercentage { XCTAssertNil(ids.per90, "\(stat.name) is a percentage, which has no per 90") }
        }
        XCTAssertEqual(RulesEngine.playerStatIDs.count, PlayerStat.allCases.count)
        let totals = RulesEngine.playerStatIDs.values.map(\.total)
        XCTAssertEqual(Set(totals).count, totals.count, "no two stats share an id")
    }
}
