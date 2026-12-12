import Foundation
import StarshipAnalysis
import StarshipCore
@testable import StarshipMCP
import StarshipSearch
import XCTest

/// FM gives some people no ID at first: their uid is its placeholder, 4294967295, which several have at once, as eight staff
/// FM made together at the start of a Barcelona save did. It names none of them, so it's never offered or looked up.
final class NoIDToolTests: XCTestCase {
    private static let placeholder = Int(Person.noID)

    override func tearDown() {
        GameRules.engine = nil
        super.tearDown()
    }

    /// Two doctors at the user's club and one at a rival's, each their own person at their own record.
    private func harness(hidden: Bool = true) -> Harness {
        let harness = Harness(hidden: hidden)
        let doctors = [("Doctor Hahne", World.club), ("Doctor Eberbach", World.club), ("Doctor Mommsen", World.rivals)]
        for (offset, (name, club)) in doctors.enumerated() {
            let doctor = World.staff(Person.noID, name: name, job: "Doctor", block: 0x76_dc61_3358 + Int64(offset) * 0x400, at: club)
            doctor.index = UInt32(700 + offset)
            doctor.prepare()
            harness.source.database.staff.append(doctor)
        }
        return harness
    }

    func testThePlaceholderIsSaidToBeNoOne() throws {
        let harness = harness()
        for arguments: JSON in [["uid": .int(Self.placeholder)], ["uid": .int(Self.placeholder), "kind": "staff"],
                                ["uid": .int(Self.placeholder), "kind": "player"]] {
            let refusal = try harness.refusal("person", arguments)
            XCTAssertTrue(refusal.contains("FM's placeholder for people it hasn't given an ID yet"), refusal)
            XCTAssertFalse(refusal.contains("Doctor"), refusal)
        }
        let compare = try harness.refusal("compare", ["uids": [.int(Self.placeholder), 501]])
        XCTAssertTrue(compare.contains("placeholder"), compare)
        let together = try harness.refusal("compare", ["uids": [.int(Self.placeholder), .int(Self.placeholder)]])
        XCTAssertTrue(together.contains("placeholder"), together)
        let joining = try harness.refusal("squad_rules", ["add": [.int(Self.placeholder)]])
        XCTAssertTrue(joining.contains("placeholder"), joining)

        try harness.saveDevelopment(World.history())
        let development = try harness.refusal("development", ["uid": .int(Self.placeholder)])
        XCTAssertTrue(development.contains("placeholder"), development)
    }

    /// With Hidden attributes on and off alike.
    func testListsGiveThemNoUID() throws {
        for hidden in [true, false] {
            let harness = harness(hidden: hidden)
            let staff = try harness.answer("staff")
            XCTAssertEqual(staff["staff"], 4, "the manager, the coach and both doctors")
            let doctors = staff.rowsByName.filter { $0["Job"] == "Doctor" }
            XCTAssertEqual(doctors.count, 2)
            XCTAssertTrue(doctors.allSatisfy { $0["uid"] == .null }, "\(doctors)")
            XCTAssertEqual(staff.rowsByName.filter { $0["uid"] != .null }.compactMap { $0["uid"]?.int }.sorted(), [500, 501])

            let found = try harness.answer("search_staff", ["job": "Doctor"])
            XCTAssertEqual(found["found"], 3)
            XCTAssertTrue(found.rowsByName.allSatisfy { $0["uid"] == .null })
            for answer in [staff, found] {
                XCTAssertFalse(answer.text.contains(String(Self.placeholder)), answer.text)
                if !hidden { XCTAssertNil(answer.text.range(of: World.hiddenNumbers, options: .regularExpression), answer.text) }
            }
        }
    }

    /// FM Starship's record of the squad, or a shortlist, that holds the placeholder doesn't take it for any of them.
    func testARecordOrShortlistHoldingThePlaceholderNamesNoOne() throws {
        let harness = harness()
        var history = World.history()
        history[history.count - 1].players[Person.noID] = DevelopmentStore.Row(name: "Doctor Hahne", ca: 100, pa: 120)
        try harness.saveDevelopment(history)
        let development = try harness.answer("development")
        XCTAssertFalse(development.text.contains(String(Self.placeholder)), development.text)

        try harness.saveShortlist("Medics", isStaff: true, uids: [Person.noID, 501])
        let medics = try harness.answer("shortlist", ["name": "Medics"])
        XCTAssertEqual(medics["people"], 1)
        XCTAssertEqual(medics["not_in_this_save"], 1)
        XCTAssertEqual(medics.rowsByName.map { $0["uid"] }, [501])
    }
}
