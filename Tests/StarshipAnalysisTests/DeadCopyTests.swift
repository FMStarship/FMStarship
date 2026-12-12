@testable import StarshipCore
import XCTest

/// FM can keep a dead copy of the world, and a free agent there has no contract to give it away.
final class DeadCopyTests: XCTestCase {
    func testARegionWhoseContractsNameSomeoneElseIsDead() {
        // The counts from a real save: in the dead copy, 11,795 people's contracts named the live person and one named its own.
        let dead = GameReader.deadRegions(confirmed: [0x70: 1, 0x72: 39_848, 0x78: 5_091], stale: [0x70: 11_795])
        XCTAssertEqual(dead, [0x70])
    }

    func testARegionWithNoContractsIsKept() {
        XCTAssertEqual(GameReader.deadRegions(confirmed: [0x72: 100], stale: [:]), [])
    }

    func testAFewStaleContractsDoNotCondemnALiveRegion() {
        XCTAssertEqual(GameReader.deadRegions(confirmed: [0x72: 100], stale: [0x72: 3]), [])
    }

    private func record(uid: UInt32, region: Int64, at slot: Int64, contract: Bool = false, stale: Bool = false) -> GameReader.Pending {
        let person = Staff()
        person.uid = uid
        person.block = region << 32 | slot
        let item = GameReader.Pending(person)
        if contract { item.contract = 0x1000 }
        item.stale = stale
        return item
    }

    /// People FM hasn't given an ID yet are kept when they have a contract, each of them. Free agents without one are left
    /// out: on a live save they were retired people, or the player record of someone with a staff record that has an ID.
    func testOnlyContractedPeopleWithoutAnIDAreKept() {
        let live: Int64 = 0x72, other: Int64 = 0x78, dead: Int64 = 0x70
        let kept = GameReader.liveRecords([
            record(uid: 10, region: live, at: 1, contract: true),
            record(uid: Person.noID, region: live, at: 2, contract: true),
            record(uid: Person.noID, region: other, at: 12, contract: true),
            record(uid: 11, region: dead, at: 3, contract: true, stale: true),
            record(uid: 12, region: dead, at: 4, contract: true, stale: true),
            record(uid: Person.noID, region: live, at: 5),
            record(uid: Person.noID, region: live, at: 6),
            record(uid: Person.noID, region: other, at: 7),
            record(uid: Person.noID, region: dead, at: 8),
            // Free agents with an ID: one copy each, from the region with the most confirmed records, and none for
            // someone with a contract.
            record(uid: 20, region: other, at: 9),
            record(uid: 20, region: live, at: 10),
            record(uid: 10, region: other, at: 11),
        ])
        let blocks = Set(kept.map(\.person.block))
        XCTAssertEqual(blocks, [live << 32 | 1, live << 32 | 2, other << 32 | 12, live << 32 | 10])
        XCTAssertEqual(kept.count, blocks.count)
    }
}
