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

    /// Takes job is FM's answer for each person asked, so of two coaches without an ID, only the one FM says would join has
    /// one, and only he is asked.
    func testTakesJobIsEachPersonsOwn() throws {
        let engine = FakeEngine()
        let harness = Harness(engine: engine)
        let coaches = [("Joins Readily", 0x76_dc61_4000 as Int64), ("Stays Where He Is", 0x76_dc61_4400 as Int64)].enumerated().map { offset, entry in
            let coach = World.staff(Person.noID, name: entry.0, job: "Coach", block: entry.1, at: World.rivals)
            coach.index = UInt32(710 + offset)
            coach.stars = [5, 5, 5, 5, 5, 5, 5, 5, 5]
            coach.prepare()
            return coach
        }
        harness.source.database.staff += coaches
        engine.staffWontJoinRecords = [coaches[1].block]
        let answer = try harness.answer("recommend_staff", ["role": "Coach", "only_join": false])
        let rows = Dictionary(grouping: answer.rowsByName.filter { $0["uid"] == .null }, by: { $0["Name"]?.string ?? "" })
        XCTAssertEqual(rows["Joins Readily"]?.first?["Would join"], "First team")
        XCTAssertEqual(rows["Joins Readily"]?.first?["Takes job"], "Yes")
        XCTAssertEqual(rows["Stays Where He Is"]?.first?["Would join"], "No")
        XCTAssertEqual(rows["Stays Where He Is"]?.first?["Takes job"], .null, "empty")
        XCTAssertEqual(engine.staffJobsAsked.filter { $0.uid == Person.noID }.count, 1)
    }

    /// FM's fitness and match records are read once for each person in an answer, not once for everyone without an ID.
    func testTheirFitnessAndMatchesAreTheirOwn() throws {
        let engine = FakeEngine()
        let db = World.database()
        let players = [(9_400, 0x76_dc64_0000 as Int64), (6_100, 0x76_dc64_0400 as Int64)].enumerated().map { offset, entry in
            let player = World.player(Person.noID, name: "New Player \(offset + 1)", age: 19, ca: 100, pa: 140)
            player.index = UInt32(720 + offset)
            player.block = entry.1
            player.fitness = Fitness(condition: entry.0, sharpness: 5_000)
            return player
        }
        db.stateOff = [:]
        let condition = try XCTUnwrap(Toolbox.stateFields(db, engine, nil, nil).first { $0.name == "Condition" })
        XCTAssertNotEqual(condition.value(players[0]), condition.value(players[1]))
        XCTAssertEqual(condition.value(players[1]), Toolbox.stateFields(db, engine, nil, nil).first { $0.name == "Condition" }?.value(players[1]))

        let histories = Toolbox.Histories(engine)
        for player in players + players { _ = histories.of(player) }
        XCTAssertEqual(engine.historiesAsked, players.map(\.block), "each asked for once")
    }

    /// The staff overview suggests someone for each weak place, and nobody twice. Two people without an ID are two: once
    /// one is suggested for the first weak physio, the other is still there for the second.
    func testTheStaffOverviewSuggestsEachOne() throws {
        GameRules.engine = FakeEngine()
        let db = World.database()
        func physio(_ name: String, uid: UInt32, block: Int64, at club: String, physiotherapy: UInt8) -> Staff {
            let physio = World.staff(uid, name: name, job: "Physio", block: block, at: club)
            physio.index = UInt32(block & 0xffff)
            physio.attr[Names.staffIndex["Physiotherapy"]!] = physiotherapy
            physio.prepare()
            return physio
        }
        db.staff += [physio("Weak One", uid: 601, block: 601, at: World.club, physiotherapy: 6),
                     physio("Weak Two", uid: 602, block: 602, at: World.club, physiotherapy: 7),
                     physio("Best Without ID", uid: Person.noID, block: 0x76_dc61_0703, at: World.rivals, physiotherapy: 19),
                     physio("Next Without ID", uid: Person.noID, block: 0x76_dc61_0704, at: World.rivals, physiotherapy: 18)]
        let session = AnalysisSession(db: db, club: ChosenClub(team: World.team, name: World.club, manager: 500),
                                      display: DisplayOptions(reveal: .numbers, showHidden: true))
        let overview = StaffOverview(session: session)
        let weak = overview.rows.filter { ["Weak One", "Weak Two"].contains($0.name) }
        XCTAssertEqual(weak.count, 2)
        XCTAssertTrue(weak.allSatisfy(\.searches))
        var taken = Set<UInt32>()
        let suggested = weak.map { row -> String in
            let result = overview.search(row, taken: &taken, isCancelled: { false })
            guard case .hire(let hire)? = result else {
                XCTFail("nobody suggested for \(row.name): \(String(describing: result))")
                return ""
            }
            return hire.name
        }
        XCTAssertEqual(Set(suggested), ["Best Without ID", "Next Without ID"])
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
