@testable import StarshipCore
import XCTest

/// A failed self-check has to reach the screen, so what it found has to come back out of `checks`.
final class SelfCheckTests: XCTestCase {
    private func healthyRead() -> Database {
        let db = Database()
        db.players = (1...1000).map { uid in
            let player = Player()
            player.uid = UInt32(uid)
            player.commonName = "Player \(uid)"
            player.club = "Testing FC"
            player.ca = 100
            player.pa = 120
            return player
        }
        return db
    }

    func testAReadThatPassesHasNothingToSay() {
        let db = healthyRead()
        db.checks = GameReader.selfCheck(db)
        XCTAssertEqual(db.checks, "PASS")
        XCTAssertNil(db.checkProblems)
    }

    func testAFailedCheckSaysWhatItFound() {
        let db = healthyRead()
        db.players[0].pa = 50
        db.checks = GameReader.selfCheck(db)
        XCTAssertEqual(db.checkProblems, "PA below CA")
    }

    /// Eight staff FM made together at the start of a Barcelona save, each with FM's placeholder for a uid as it hadn't given
    /// them an ID yet: different people, so not duplicates.
    private func withoutIDs(_ db: Database) {
        db.staff = (0..<8).map { offset in
            let staff = Staff()
            staff.uid = Person.noID
            staff.block = 0x76_dc61_3358 + Int64(offset) * 0x400
            staff.commonName = "Doctor \(offset)"
            staff.club = "Club \(offset)"
            return staff
        } + (1...20).map { uid in
            let staff = Staff()
            staff.uid = UInt32(5000 + uid)
            staff.commonName = "Coach \(uid)"
            return staff
        }
    }

    func testPeopleWithoutAnIDYetAreNotDuplicates() {
        let db = healthyRead()
        withoutIDs(db)
        db.players += (0..<3).map { offset in
            let player = Player()
            player.uid = Person.noID
            player.commonName = "Newgen \(offset)"
            player.club = "Testing FC"
            player.ca = 80
            player.pa = 140
            return player
        }
        db.checks = GameReader.selfCheck(db)
        XCTAssertEqual(db.checks, "PASS")
    }

    func testARealDuplicateStillFails() {
        let staffTwice = healthyRead()
        withoutIDs(staffTwice)
        staffTwice.staff[9].uid = staffTwice.staff[8].uid
        staffTwice.checks = GameReader.selfCheck(staffTwice)
        XCTAssertEqual(staffTwice.checkProblems, "duplicate staff")

        let playerTwice = healthyRead()
        withoutIDs(playerTwice)
        playerTwice.players[1].uid = playerTwice.players[0].uid
        playerTwice.checks = GameReader.selfCheck(playerTwice)
        XCTAssertEqual(playerTwice.checkProblems, "duplicate players")
    }

    func testAnUncheckedDatabaseHasNothingToSay() {
        XCTAssertNil(Database().checkProblems)
    }
}
