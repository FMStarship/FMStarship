@testable import FMStarshipUI
import StarshipCore
import StarshipFiles
import StarshipSearch
import XCTest

/// FM gives some people no ID at first: their uid is its placeholder, which several have at once, as eight staff FM made
/// together at the start of a Barcelona save did. A profile, Compare and the profile inside FM open the right one, and only
/// in the read they're from. No shortlist gets the placeholder. Shortlists here are files in a temporary folder, never FM's.
@MainActor
final class NoIDLookupTests: XCTestCase {
    private var saved = Settings()
    private var folder: URL!

    override func setUpWithError() throws {
        saved = Settings.current
        Settings.current = Settings()
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("NoIDLookupTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        GameRules.engine = nil
        Settings.current = saved
        try FileManager.default.removeItem(at: folder)
    }

    private func staff(_ name: String, uid: UInt32, block: Int64) -> Staff {
        let staff = Staff()
        staff.uid = uid
        staff.block = block
        staff.index = UInt32(block & 0xffff)
        staff.commonName = name
        staff.job = "Doctor"
        staff.prepare()
        return staff
    }

    /// The eight, a coach FM has given an ID, and a player of each kind. A read's time is the clock's, to the nanosecond.
    private func read(at time: Date = Date(timeIntervalSinceReferenceDate: 800_000_000.123456789)) -> (db: Database, doctors: [Staff]) {
        let db = Database()
        db.readAt = time
        let doctors = ["Jochen Hahne", "Helge Eberbach", "Hauke Mommsen", "Daniel Lay", "Gunther Metz", "Doctor Six", "Doctor Seven",
                       "Doctor Eight"].enumerated().map { staff($1, uid: Person.noID, block: 0x76_dc61_3358 + Int64($0) * 0x400) }
        db.staff = doctors + [staff("Coach One", uid: 501, block: 501)]
        db.players = [(Person.noID, "New Player", Int64(0x76_dc64_0000)), (1, "Old Player", 1)].map { uid, name, block in
            let player = Player()
            player.uid = uid
            player.block = block
            player.commonName = name
            player.prepare()
            return player
        }
        return (db, doctors)
    }

    private func opened(_ model: AppModel) -> () -> [StarshipWindow] {
        var windows: [StarshipWindow] = []
        model.openInsideGame = { windows.append($0) }
        return { windows }
    }

    func testEachOpensAsThemselves() throws {
        let model = AppModel()
        let (db, doctors) = read()
        model.install(NewData(db))
        let windows = opened(model)

        for doctor in doctors { model.openProfile(doctor) }
        let refs = windows().compactMap { window -> PersonRef? in
            guard case .profile(let ref?) = window else { return nil }
            return ref
        }
        XCTAssertEqual(refs.count, 8)
        XCTAssertEqual(Set(refs).count, 8, "a profile each, not one for all eight")
        for (ref, doctor) in zip(refs, doctors) {
            XCTAssertTrue(model.person(ref) === doctor, doctor.name)
        }

        model.compare([doctors[1], doctors[0], db.staff[8]])
        guard case .compare(let compared)? = windows().last else { return XCTFail("Compare didn't open") }
        XCTAssertEqual(compared.compactMap { model.person($0)?.name }, ["Helge Eberbach", "Jochen Hahne", "Coach One"])

        let coach = model.ref(db.staff[8])
        XCTAssertNil(coach.block, "someone with an ID is found by it")
        XCTAssertTrue(model.person(coach) === db.staff[8])
        XCTAssertTrue(model.person(model.ref(db.players[0])) === db.players[0])
        let elsewhere = staff("Not In This Read", uid: Person.noID, block: db.players[0].block)
        XCTAssertNil(model.person(PersonRef(elsewhere, readAt: db.readAt)), "the new player's record, but no member of staff's")
    }

    /// The same record in another read may be someone else, and a ref with the placeholder but no record, as an older
    /// version's window keeps, is nobody's.
    func testOnlyTheirOwnReadFindsThem() throws {
        let model = AppModel()
        let first = read()
        model.install(NewData(first.db))
        let ref = model.ref(first.doctors[3])
        // Profile and Compare windows are opened with refs, which SwiftUI keeps as JSON: the read's time must come back exact.
        let kept = try JSONDecoder().decode(PersonRef.self, from: JSONEncoder().encode(ref))
        XCTAssertEqual(kept, ref)
        XCTAssertEqual(kept.readAt, first.db.readAt)
        XCTAssertTrue(model.person(kept) === first.doctors[3])
        let compared = try JSONDecoder().decode([PersonRef].self, from: JSONEncoder().encode(first.doctors.prefix(2).map(model.ref)))
        XCTAssertTrue(zip(compared.map(model.person), first.doctors.prefix(2)).allSatisfy { $0 === $1 })

        let older = try JSONDecoder().decode(PersonRef.self, from: Data(#"{"uid": 4294967295, "isStaff": true}"#.utf8))
        XCTAssertNil(model.person(older))

        let second = read(at: first.db.readAt.addingTimeInterval(60))
        model.install(NewData(second.db))
        XCTAssertNil(model.person(ref))
        XCTAssertTrue(model.person(model.ref(second.doctors[3])) === second.doctors[3])
    }

    /// FM's rules, answering only how long an injury lasts, and keeping whose it was asked about.
    private final class Engine: GameRulesEngine {
        private let lock = NSLock()
        private var records: [Int64] = []
        var asked: [Int64] { lock.withLock { records } }

        var supportsInjuryDays: Bool { true }
        func injuryReturnDays(player: Player) -> Int? {
            lock.withLock { records.append(player.block) }
            return 14
        }
        func interest(player: Player, team: Int64) -> (transfer: JoinInterest, loan: JoinInterest)? { nil }
        func staffInterest(staff: Staff, team: Int64, level: Int) -> Bool? { nil }
        func preferredJob(staff: Staff) -> Int? { nil }
        func jobPreferences(staff: Staff) -> [UInt8]? { nil }
        func roleRows(player: Player, team: Int64) -> [RoleRow]? { nil }
        func seasonStats(player: Player, season: Int) -> SeasonStats? { nil }
        func form(player: Player) -> String? { nil }
    }

    /// A cell that needs FM, as Days out does, is asked about once for each person: two without an ID are two.
    func testCellsAreCheckedForEachOne() throws {
        let model = AppModel()
        model.install(NewData(read().db))
        let engine = Engine()
        GameRules.engine = engine
        let injured = (0..<2).map { offset -> Player in
            let player = Player()
            player.uid = Person.noID
            player.block = 0x76_dc65_0000 + Int64(offset) * 0x400
            player.index = UInt32(900 + offset)
            player.injury = Injury()
            return player
        }
        let column = try XCTUnwrap(Columns.forPlayers().first { $0.name == "Days out" })
        for player in injured + injured { model.cellNeedsCheck(player, column) }
        let deadline = Date().addingTimeInterval(5)
        while engine.asked.count < 2, Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
        XCTAssertEqual(engine.asked.sorted(), injured.map(\.block), "each asked about once")
    }

    func testAShortlistNeverGetsThePlaceholder() throws {
        let model = AppModel()
        let (db, doctors) = read()
        model.install(NewData(db))
        let url = try ShortlistFile.create(name: "Medics", isStaff: true, uids: [502], in: folder)

        model.addToShortlist([doctors[1], db.staff[8]], at: url)
        XCTAssertEqual(try ShortlistFile.read(url).uids, [502, 501])
        XCTAssertTrue(model.status.hasSuffix("Left out Helge Eberbach: FM hasn't given them an ID yet, and a shortlist needs one."),
                      model.status)

        model.addToShortlist(Array(doctors.prefix(3)), at: url)
        XCTAssertEqual(try ShortlistFile.read(url).uids, [502, 501])
        XCTAssertEqual(model.status, "Left out 3 people FM hasn't given an ID yet: a shortlist needs one.")

        // A list that holds the placeholder anyway shows none of them.
        let filter = ShortlistFilter(uids: [Person.noID, 501], myClub: "")
        XCTAssertFalse(doctors.contains { filter.includes($0) })
        XCTAssertTrue(filter.includes(db.staff[8]))
    }
}
