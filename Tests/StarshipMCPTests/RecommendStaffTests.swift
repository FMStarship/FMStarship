import StarshipAnalysis
import StarshipCore
@testable import StarshipMCP
import StarshipSearch
import XCTest

/// recommend_staff: the app's Recommended staff, narrowed to who FM says would join.
final class RecommendStaffTests: XCTestCase {
    override func tearDown() {
        GameRules.engine = nil
        super.tearDown()
    }

    /// Besides the world's own staff, a coach out of work, a better coach at Rivals FC who wouldn't come, and an assistant
    /// manager there who doesn't coach.
    private func harness(_ engine: FakeEngine? = FakeEngine(), hidden: Bool = true, reveal: Reveal = .exact) -> Harness {
        let harness = Harness(hidden: hidden, reveal: reveal, engine: engine)
        let free = World.staff(503, name: "Free Coach", job: "", block: 503, at: "")
        free.wage = 0
        let stays = World.staff(505, name: "Stays Put", job: "Coach", block: 505, at: World.rivals)
        stays.stars = [5, 5, 5, 3, 2.5, 2.5, 1, 2, 2]
        let assistant = World.staff(504, name: "Rival Assistant", job: "Assistant Manager", block: 504, at: World.rivals)
        // No training stars, so he's no coach: the coaches' pool takes anyone in a coaching job, as the app's does.
        assistant.stars = [Double](repeating: 0, count: 9)
        for person in [free, stays, assistant] { person.prepare() }
        harness.source.database.staff += [free, stays, assistant]
        engine?.staffWontJoin = [505]
        return harness
    }

    private func uids(_ answer: JSON) -> [Int] { answer.rowsByName.compactMap { $0["uid"]?.int } }

    func testTheListIsThoseFMSaysWouldJoin() throws {
        let answer = try harness().answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(answer["role"], "Coach")
        XCTAssertEqual(answer["team"], "First team")
        XCTAssertEqual(Set(uids(answer)), [502, 503], "not the coach who wouldn't come, nor the club's own")
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Would join"] == "First team" })
        let interest = answer["interest"]?.string ?? ""
        XCTAssertTrue(interest.hasPrefix("Everyone listed is someone FM says would join Testing FC's first team and take the job of coach. "),
                      interest)
        XCTAssertTrue(interest.contains("Takes job is the same rule of FM's asked about the job of coach at the first team"), interest)
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Takes job"] == "Yes" })
        XCTAssertNil(answer["wants_job_note"], "a coach's preference is a coach's")
        XCTAssertTrue(answer["head"]?.string?.hasPrefix("You have 1 coach;") ?? false, answer["head"]?.text ?? "")
        XCTAssertTrue(answer["status"]?.string?.contains("who'd join your first team") ?? false)
        XCTAssertEqual(Array(answer.columnNames.prefix(4)), ["uid", "Name", "Age", "Job now"])
        XCTAssertTrue(answer.columnNames.contains("vs your best"))
        XCTAssertTrue(answer["wage_max"]?.string?.contains("wage room") ?? false, "the box starts at the wage room, and says so")
        XCTAssertTrue(answer["not_available"]?.string?.contains("staff limits") ?? false)
    }

    func testWithOnlyJoinFalseEveryoneIsListedWithFMsAnswer() throws {
        let engine = FakeEngine()
        let answer = try harness(engine).answer("recommend_staff", ["role": "Coach", "only_join": false])
        XCTAssertEqual(uids(answer).first, 505, "the best coach first, though he wouldn't come")
        let byUID = Dictionary(uniqueKeysWithValues: answer.rowsByName.map { ($0["uid"]?.int ?? 0, $0) })
        XCTAssertEqual(byUID[505]?["Would join"], "No")
        XCTAssertEqual(byUID[502]?["Would join"], "First team")
        XCTAssertTrue(answer["interest"]?.string?.hasPrefix("Not narrowed to who'd join.") ?? false)
        XCTAssertFalse(answer["status"]?.string?.contains("join") ?? true)
    }

    func testAWrongRoleIsAnsweredWithTheList() throws {
        let harness = harness()
        let wrong = try harness.refusal("recommend_staff", ["role": "Kit Man"])
        XCTAssertTrue(wrong.contains("Assistant Manager") && wrong.contains("Set Piece Coach"), wrong)
        XCTAssertTrue(try harness.refusal("recommend_staff").contains("needs a role"))
        XCTAssertTrue(try harness.refusal("recommend_staff", ["role": "Coach", "level": "senior"]).contains("first_team, reserves, youth"))
        XCTAssertEqual(try harness.answer("recommend_staff", ["role": "assistant manager"])["role"], "Assistant Manager")
    }

    func testALevel() throws {
        let harness = harness()
        // FM says yes for the first team only.
        let reserves = try harness.answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        XCTAssertEqual(reserves["team"], "Reserves")
        XCTAssertTrue(uids(reserves).isEmpty)
        XCTAssertTrue(reserves["interest"]?.string?.hasPrefix("Nobody FM says would join Testing FC's Reserves passes these settings. "
                                                              + "FM couldn't be asked whether they'd take this job itself") ?? false,
                      "the team's own name, as the screen writes it, and without the board's limits no team to ask about the job "
                      + "at: \(reserves["interest"]?.text ?? "")")
        XCTAssertTrue(reserves["status"]?.string?.contains("only_join false") ?? false, reserves["status"]?.text ?? "")
        XCTAssertEqual(reserves["not_available"], "Not available on this version: the board's staff limits, whether they'd take this job.",
                       "Takes job at reserves needs a team to ask at, and says it's gone")
        let open = try harness.answer("recommend_staff", ["role": "Coach", "level": "reserves", "only_join": false])
        XCTAssertFalse(uids(open).isEmpty)
        // A club-wide job takes the level for who'd join.
        let assistant = try harness.answer("recommend_staff", ["role": "Assistant Manager", "level": "youth"])
        XCTAssertEqual(assistant["team"], "Youth team")
        XCTAssertTrue(uids(assistant).isEmpty)
        let first = uids(try harness.answer("recommend_staff", ["role": "Assistant Manager"]))
        XCTAssertTrue(first.contains(504) && !first.contains(505), "\(first)")
        XCTAssertTrue(try harness.refusal("recommend_staff", ["role": "Manager"]).contains("reserves or youth"))
        XCTAssertEqual(try harness.answer("recommend_staff", ["role": "Manager", "level": "youth"])["team"], "Youth team")
    }

    func testWhenFMCouldntBeAskedTheListIsntPresentedAsWhoWouldCome() throws {
        let engine = FakeEngine()
        engine.staffAnswers = false
        let unanswered = try harness(engine).answer("recommend_staff", ["role": "Coach"])
        let said = unanswered["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("FM gave no answer about who'd join for any of the 3 people it was asked about, so this list isn't narrowed"), said)
        XCTAssertTrue(said.contains("If asking again gives the same, FM can't answer it for Testing FC"), said)
        XCTAssertTrue(uids(unanswered).contains(505))
        XCTAssertTrue(unanswered.rowsByName.allSatisfy { $0["Would join"] == .null })
        XCTAssertFalse(unanswered["status"]?.string?.contains("join") ?? true)

        let noRules = try harness(nil).answer("recommend_staff", ["role": "Coach"])
        XCTAssertTrue(noRules["interest"]?.string?.contains("FM's rules are off") ?? false)
        XCTAssertTrue(uids(noRules).contains(505))

        let noManager = harness()
        noManager.source.database.humanClubs = [(team: 1, name: World.club, manager: 0)]
        let answer = try noManager.answer("recommend_staff", ["role": "Coach"])
        XCTAssertTrue(answer["interest"]?.string?.contains("found no manager at Testing FC") ?? false)
        XCTAssertFalse(answer["status"]?.string?.contains("join") ?? true)
    }

    func testWageAgeAndLimit() throws {
        let harness = harness()
        let cheap = try harness.answer("recommend_staff", ["role": "Coach", "wage_max": 1500])
        XCTAssertEqual(uids(cheap), [503], "only the coach out of work, whose wage is to agree")
        XCTAssertNil(cheap["wage_max"])
        XCTAssertTrue(uids(try harness.answer("recommend_staff", ["role": "Coach", "age_max": 40])).isEmpty)
        let one = try harness.answer("recommend_staff", ["role": "Coach", "limit": 1])
        XCTAssertEqual(uids(one).count, 1)
        XCTAssertNil(one["found"], "FM is asked until one would join, not 25")
        XCTAssertTrue(try harness.refusal("recommend_staff", ["role": "Coach", "limit": 26]).contains("1 to 25"))
    }

    /// 610 coaches at Rivals FC who wouldn't come, as good as the world's own and ranked after them.
    private func addCrowd(_ harness: Harness, _ engine: FakeEngine) {
        let crowd = (0..<610).map { i in
            let person = World.staff(UInt32(1000 + i), name: "Crowd \(i)", job: "Coach", block: Int64(1000 + i), at: World.rivals)
            person.prepare()
            return person
        }
        harness.source.database.staff += crowd
        engine.staffWontJoin.formUnion(crowd.map(\.uid))
    }

    func testFMIsAskedAboutTheBest600AtMostAndSaysSo() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        addCrowd(harness, engine)
        let answer = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(uids(answer), [502, 503])
        XCTAssertEqual(engine.staffAsked.count, 600, "the best 600 and no further")
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's first team and take the job of coach."), said)
        XCTAssertTrue(said.contains("FM was asked about the best 600 for the job who pass these settings and no further"), said)
        XCTAssertTrue(said.contains("a lower wage_max, an age_max or a nation reaches others."), said)

        // Nobody to find: still not "Nobody", as FM wasn't asked about everyone. FM's answers last the session, so a new one.
        let noneEngine = FakeEngine()
        let noneHarness = self.harness(noneEngine)
        addCrowd(noneHarness, noneEngine)
        noneEngine.staffWontJoin.formUnion([502, 503])
        let none = try noneHarness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertTrue(uids(none).isEmpty)
        XCTAssertTrue(none["interest"]?.string?.hasPrefix("None of those FM answered for would join") ?? false, none["interest"]?.text ?? "")

        // Without the cap nothing says it stopped short.
        let few = try self.harness().answer("recommend_staff", ["role": "Coach"])
        XCTAssertFalse(few["interest"]?.string?.contains("best 600") ?? true)
    }

    /// The app's screen gives neither a cap nor how many it wants, and looks as far as it takes to find 25.
    func testTheScreensSearchIsUncapped() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        addCrowd(harness, engine)
        GameRules.engine = engine
        let session = AnalysisSession(db: harness.source.database, club: ChosenClub(team: 1, name: World.club, manager: 500),
                                      display: DisplayOptions(reveal: .numbers, showHidden: true))
        let recommender = StaffRecommender(session: session)
        let role = try XCTUnwrap(StaffRoles.all.first { $0.name == "Coach" })
        let options = StaffSearchOptions(role: role, maxWage: "")
        let table = try XCTUnwrap(recommender.find(options))
        XCTAssertFalse(table.stoppedAtDeepest)
        XCTAssertEqual(engine.staffAsked.count, 613, "everyone ranked, as the screen has always looked")
        XCTAssertEqual(table.people.map(\.uid), [502, 503])
        let capped = try XCTUnwrap(recommender.find(options, wanted: 1, deepest: 2))
        XCTAssertFalse(capped.stoppedAtDeepest, "it found the one it wanted")
        XCTAssertEqual(capped.people.map(\.uid), [502])
        let short = try XCTUnwrap(recommender.find(options, wanted: 5, deepest: 3))
        XCTAssertTrue(short.stoppedAtDeepest, "two would join among the best three, fewer than five")
    }

    func testPeopleFMDidntAnswerForAreLeftOutAndSaidSo() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        engine.staffUnanswered = [502]
        let some = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(uids(some), [503])
        let expected = "Everyone listed is someone FM says would join Testing FC's first team and take the job of coach. FM didn't "
            + "answer for 1 of the people it was asked about, so they're left out; asking again may get their answers. FM's staff search"
        XCTAssertTrue(some["interest"]?.string?.hasPrefix(expected) ?? false, some["interest"]?.text ?? "")

        // A failure isn't remembered, so asking again gets the answer.
        engine.staffUnanswered = []
        let again = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(Set(uids(again)), [502, 503])
        XCTAssertFalse(again["interest"]?.string?.contains("didn't answer") ?? true)

        // FM answers about the coach who wouldn't come, but about nobody who would. A new session, as FM's answers last one.
        let noneEngine = FakeEngine()
        noneEngine.staffUnanswered = [502, 503]
        let none = try self.harness(noneEngine).answer("recommend_staff", ["role": "Coach"])
        XCTAssertTrue(uids(none).isEmpty)
        let said = none["interest"]?.string ?? ""
        XCTAssertFalse(said.hasPrefix("Nobody"), said)
        XCTAssertTrue(said.hasPrefix("None of those FM answered for would join Testing FC's first team and take the job of coach. FM "
                                     + "didn't answer for 2 of"), said)
    }

    func testTheWageNoteIsTheCapUsed() throws {
        let harness = harness()
        harness.source.database.budgets = [1: (transfer: 5_000_000, wageRoom: 12_345)]
        let dear = World.staff(506, name: "Dear Coach", job: "Coach", block: 506, at: World.rivals)
        dear.stars = [5, 5, 5, 3, 2.5, 2.5, 1, 2, 2]
        dear.wage = 12_340
        dear.prepare()
        harness.source.database.staff.append(dear)
        let capped = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertFalse(uids(capped).contains(506), "the box starts at 12.3K, so 12,340 is over it")
        let note = capped["wage_max"]?.string ?? ""
        XCTAssertTrue(note.contains("12,300 p/w") && !note.contains("12,345"), note)
        XCTAssertEqual(uids(try harness.answer("recommend_staff", ["role": "Coach", "wage_max": 13000])).first, 506)

        harness.source.database.budgets = [1: (transfer: 5_000_000, wageRoom: 0)]
        let open = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertNil(open["wage_max"], "no wage room, no cap")
        XCTAssertTrue(uids(open).contains(506))
    }

    func testFMStarsGoWithAbility() throws {
        XCTAssertTrue(try harness().answer("recommend_staff", ["role": "Coach"]).columnNames.contains("FM stars"))
        XCTAssertFalse(try harness(hidden: true, reveal: .hidden).answer("recommend_staff", ["role": "Coach"]).columnNames.contains("FM stars"))
        XCTAssertFalse(try harness(hidden: false).answer("recommend_staff", ["role": "Coach"]).columnNames.contains("FM stars"))
    }

    // MARK: Whether they'd take the job

    func testSomeoneWhoWouldJoinButNotTakeTheJobIsLeftOut() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        engine.staffWontTake = [502]
        let answer = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(uids(answer), [503], "FM says 502 would join but wouldn't take the job")
        XCTAssertTrue(engine.staffJobsAsked.contains { $0.uid == 502 && $0.job == 2 && $0.at == World.team }, "coach, at the first team")
        XCTAssertFalse(engine.staffJobsAsked.contains { $0.uid == 505 }, "nobody FM says wouldn't join is asked about the job")

        let open = try harness.answer("recommend_staff", ["role": "Coach", "only_join": false])
        let byUID = Dictionary(uniqueKeysWithValues: open.rowsByName.map { ($0["uid"]?.int ?? 0, $0) })
        XCTAssertEqual(byUID[502]?["Would join"], "First team", "Would join stays FM's answer about the club and the team")
        XCTAssertEqual(byUID[502]?["Takes job"], "No")
        XCTAssertEqual(byUID[503]?["Takes job"], "Yes")
        XCTAssertEqual(byUID[505]?["Takes job"], .null, "only asked for those FM says would join")
        XCTAssertFalse(engine.staffJobsAsked.contains { $0.uid == 505 }, "FM's own job pick turns him down, so no question goes out")
        let said = open["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Not narrowed to who'd join.") && said.contains("Takes job is the same rule of FM's"), said)
        XCTAssertTrue(said.contains("Takes job is only asked for those FM says would join your first team, and left empty for the rest"), said)
    }

    func testWhenFMAnswersWithoutWeighingTheJobItsWhoWouldJoinAlone() throws {
        let engine = FakeEngine()
        engine.staffJobNotAsked = true
        let harness = harness(engine)
        let answer = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(Set(uids(answer)), [502, 503], "narrowed by who'd join, not left empty")
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Takes job"] == .null })
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's first team. FM couldn't be asked whether "
                                     + "they'd take this job itself"), said)
        XCTAssertFalse(said.contains("asking again"), "asking again gives the same: \(said)")
        XCTAssertFalse(answer["status"]?.string?.contains("take the job") ?? true)

        let open = try harness.answer("recommend_staff", ["role": "Coach", "only_join": false])
        XCTAssertTrue(open.rowsByName.allSatisfy { $0["Takes job"] == .null })
        XCTAssertTrue(open["interest"]?.string?.contains("FM couldn't be asked whether they'd take this job itself") ?? false,
                      open["interest"]?.text ?? "")
    }

    func testTheJobIsAskedInRankOrderUntilEnoughAreFound() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        let crowd = (0..<40).map { i in
            let person = World.staff(UInt32(2000 + i), name: "Joiner \(i)", job: "Coach", block: Int64(2000 + i), at: World.rivals)
            person.prepare()
            return person
        }
        harness.source.database.staff += crowd
        let answer = try harness.answer("recommend_staff", ["role": "Coach", "limit": 1])
        XCTAssertEqual(uids(answer).count, 1)
        XCTAssertLessThanOrEqual(engine.staffJobsAsked.count, 8, "one chunk of joiners, not the whole batch")
    }

    func testAJobIsAskedAboutWhereItIs() throws {
        let engine = FakeEngine()
        engine.staffJoinLevels = [1, 3, 4]
        engine.likeMolde()
        let harness = harness(engine)
        _ = try harness.answer("recommend_staff", ["role": "Assistant Manager", "level": "reserves", "only_join": false])
        XCTAssertFalse(engine.staffJobsAsked.isEmpty)
        XCTAssertTrue(engine.staffJobsAsked.allSatisfy { $0.job == 20 && $0.at == FakeEngine.secondTeam },
                      "a team's job at that team, the second team, which none of FM's levels is")
        let before = engine.staffJobsAsked.count
        let analyst = try harness.answer("recommend_staff", ["role": "Recruitment Analyst", "level": "reserves", "only_join": false])
        let asked = engine.staffJobsAsked.dropFirst(before)
        XCTAssertFalse(asked.isEmpty)
        XCTAssertTrue(asked.allSatisfy { $0.job == 58 && $0.at == World.team }, "a club's job where FM places it, with the first team")
        XCTAssertTrue(analyst["interest"]?.string?.contains("asked about the job of recruitment analyst at the first team") ?? false,
                      analyst["interest"]?.text ?? "")
    }

    // MARK: FM's levels and the teams they're about

    /// Molde: FM's reserves level is its U19, so Would join there isn't about the second team. The list goes by Takes job,
    /// asked at the second team itself, among people FM says would join the first team.
    func testAReservesJobFMHasNoLevelForGoesByTakesJobThere() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.staffWontTake = [503]
        let harness = harness(engine)
        let answer = try harness.answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        XCTAssertEqual(answer["team"], "2nd team")
        XCTAssertEqual(uids(answer), [502], "FM says 502 and 503 would join only the first team; 503 wouldn't take the job")
        XCTAssertTrue(engine.staffJobsAsked.allSatisfy { $0.at == FakeEngine.secondTeam && $0.job == 2 })
        XCTAssertFalse(engine.staffJobsAsked.contains { $0.uid == 505 }, "FM says 505 would join at no level")
        XCTAssertEqual(answer.rowsByName.first?["Would join"], "First team")
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would take the job of coach at Testing FC's 2nd team, among those "
                                     + "it says would join the first team."), said)
        XCTAssertTrue(said.contains("FM's staff search has no level for your 2nd team: its reserves answer is for your U19, so Would join "
                                    + "names the U19. Takes job is FM's rule asked about the job where it is"), said)
        XCTAssertTrue(answer["status"]?.string?.contains("2nd team coach who'd take the job") ?? false, answer["status"]?.text ?? "")

        // Would join names the team FM asked about: FM's reserves and youth levels are the U19, so it's named once.
        let open = FakeEngine()
        open.likeMolde()
        open.staffJoinLevels = [1, 3, 4]
        let listed = try self.harness(open).answer("recommend_staff", ["role": "Coach", "level": "reserves", "only_join": false])
        let byUID = Dictionary(uniqueKeysWithValues: listed.rowsByName.map { ($0["uid"]?.int ?? 0, $0) })
        XCTAssertEqual(byUID[502]?["Would join"], "First team, U19")
        XCTAssertEqual(byUID[505]?["Would join"], "No")
        XCTAssertEqual(byUID[505]?["Takes job"], .null)
        XCTAssertEqual(byUID[502]?["Takes job"], "Yes")
        let openSaid = listed["interest"]?.string ?? ""
        XCTAssertTrue(openSaid.contains("naming the teams it was asked about: the first team and the U19, FM's reserves and youth levels "
                                        + "being the same team"), openSaid)
        XCTAssertTrue(openSaid.contains("Takes job is only asked for those FM says would join your first team"), openSaid)
    }

    func testWithoutTakesJobAReservesJobFMHasNoLevelForIsntNarrowed() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.staffJobAnswers = false
        let answer = try harness(engine).answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        XCTAssertTrue(uids(answer).contains(505), "not narrowed by FM's answer about the U19")
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("This list isn't narrowed to people who'd come, and Takes job is empty: FM's staff search has no "
                                     + "level for Testing FC's 2nd team"), said)
        XCTAssertTrue(said.contains("FM can't be asked about the job there"), said)
    }

    /// Molde's youth level is its U19, the team FM Starship names there too, so Would join is used as it is.
    func testAYouthJobAtFMsOwnLevelKeepsWouldJoin() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        let harness = harness(engine)
        let none = try harness.answer("recommend_staff", ["role": "Coach", "level": "youth"])
        XCTAssertEqual(none["team"], "U19")
        XCTAssertTrue(uids(none).isEmpty, "FM says they'd join only the first team")
        XCTAssertFalse(none["interest"]?.string?.contains("has no level") ?? true)

        let engine2 = FakeEngine()
        engine2.likeMolde()
        engine2.staffJoinLevels = [1, 4]
        let some = try self.harness(engine2).answer("recommend_staff", ["role": "Coach", "level": "youth"])
        XCTAssertEqual(Set(uids(some)), [502, 503])
        XCTAssertTrue(engine2.staffJobsAsked.allSatisfy { $0.at == FakeEngine.under19 })
        XCTAssertTrue(some["interest"]?.string?.hasPrefix("Everyone listed is someone FM says would join Testing FC's U19 and take the job "
                                                          + "of coach.") ?? false, some["interest"]?.text ?? "")
    }

    /// Molde, with FM answering without weighing the job up: Would join at reserves is about the U19, so the list can't be
    /// narrowed at all, and nothing describes the empty Takes job as FM's answer.
    func testWhenFMDoesntWeighTheJobAtATeamFMHasNoLevelForTheListIsntNarrowed() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.staffJobNotAsked = true
        let answer = try harness(engine).answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        XCTAssertTrue(uids(answer).contains(505), "not narrowed by FM's answer about the U19")
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Takes job"] == .null })
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("This list isn't narrowed to people who'd come, and Takes job is empty: FM's staff search has no "
                                     + "level for Testing FC's 2nd team, and FM answers without weighing up the job there. Don't present "
                                     + "it as people who'd come."), said)
        XCTAssertTrue(said.contains("FM's staff search has no level for your 2nd team: its reserves answer is for your U19, so Would join "
                                    + "names the U19. FM answers without weighing up the job for your club, so Takes job is empty and "
                                    + "nothing here says who'd join your 2nd team."), said)
        XCTAssertFalse(said.contains("Takes job is FM's rule asked about the job where it is"), said)
        XCTAssertFalse(answer["not_available"]?.string?.contains("take this job") ?? false, "FM was asked; it answered without the job")

        // Someone FM gave no answer for about joining: still the same case, and it says so without calling Would join empty.
        let engine2 = FakeEngine()
        engine2.likeMolde()
        engine2.staffJobNotAsked = true
        engine2.staffUnanswered = [505]
        let some = try harness(engine2).answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        let someSaid = some["interest"]?.string ?? ""
        XCTAssertTrue(someSaid.hasPrefix("This list isn't narrowed to people who'd come, and Takes job is empty: FM's staff search has no "
                                         + "level for Testing FC's 2nd team, and FM answers without weighing up the job there."), someSaid)
        XCTAssertTrue(someSaid.contains("FM didn't answer who'd join for 1 of the people it was asked about, whose Would join is empty."),
                      someSaid)
        XCTAssertFalse(someSaid.contains("FM gave no answer about who'd join"), someSaid)
    }

    /// Without the board's limits FM Starship doesn't know which team a reserves job is at, so Takes job is asked at the team
    /// FM's own staff rule asks about at that level, the one Would join is about.
    func testWithoutTheBoardsLimitsTakesJobIsAskedAtFMsOwnTeam() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.limits = nil
        engine.staffJoinLevels = [1, 3, 4]
        let answer = try harness(engine).answer("recommend_staff", ["role": "Coach", "level": "reserves"])
        XCTAssertEqual(answer["team"], "Reserves")
        XCTAssertFalse(engine.staffJobsAsked.isEmpty)
        XCTAssertTrue(engine.staffJobsAsked.allSatisfy { $0.at == FakeEngine.under19 && $0.job == 2 })
        XCTAssertFalse(uids(answer).isEmpty)
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Takes job"] == "Yes" })
        let missing = answer["not_available"]?.string ?? ""
        XCTAssertTrue(missing.contains("the board's staff limits") && !missing.contains("take this job"), missing)
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's Reserves and take the job of coach."), said)
        XCTAssertFalse(said.contains("has no level"), said)
    }

    /// A club-wide job isn't at a team: Would join at the level asked for is used as it is, with no note about FM's levels.
    func testAClubWideJobAtMoldesReservesKeepsWouldJoin() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.staffJoinLevels = [1, 3]
        let answer = try harness(engine).answer("recommend_staff", ["role": "Recruitment Analyst", "level": "reserves"])
        let said = answer["interest"]?.string ?? ""
        XCTAssertFalse(said.contains("has no level"), said)
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's 2nd team and take the job of recruitment "
                                     + "analyst."), said)
        XCTAssertTrue(engine.staffJobsAsked.allSatisfy { $0.at == World.team }, "a club's job, with the first team")
    }

    /// GameChecks keeps FM's level teams and the jobs' teams only once FM has answered for all of them, so one failed call
    /// doesn't bring back Would join's old name for the rest of the session.
    func testTheTeamsAreAskedAgainUntilFMAnswers() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        GameRules.engine = engine
        defer { GameRules.engine = nil }
        let checks = GameChecks(club: ChosenClub(team: World.team, name: World.club, manager: 500))
        engine.failingLevelTeams = [3]
        XCTAssertNil(checks.levelTeams[1])
        XCTAssertTrue(checks.wouldJoinFits(level: 1), "can't be told while FM doesn't say")
        engine.failingLevelTeams = []
        XCTAssertEqual(checks.levelTeams[1]?.object, FakeEngine.under19)
        XCTAssertFalse(checks.wouldJoinFits(level: 1))
        XCTAssertEqual(checks.levelTeamName(level: 1), "U19")
        let calls = engine.levelTeamCalls
        _ = checks.levelTeams
        XCTAssertEqual(engine.levelTeamCalls, calls, "kept once FM answered for every level")

        let limits = engine.limits
        engine.limits = nil
        let fresh = GameChecks(club: ChosenClub(team: World.team, name: World.club, manager: 500))
        XCTAssertEqual(fresh.jobTeam(level: 1), FakeEngine.under19, "without the limits, the team FM's own rule asks about")
        XCTAssertEqual(fresh.jobTeam(level: 0), World.team)
        engine.limits = limits
        XCTAssertEqual(fresh.jobTeam(level: 1), FakeEngine.secondTeam, "read again once the limits can be")
        XCTAssertEqual(fresh.jobTeam(level: 2), FakeEngine.under19)
        for level in [-1, 3] {
            XCTAssertNil(fresh.jobTeam(level: level))
            XCTAssertNil(fresh.levelTeamName(level: level))
            XCTAssertFalse(fresh.canCheckStaffJob(level: level))
        }
    }

    /// Takes job answers asked before the board's limits could be read are about FM's own level team, the U19 at Molde. Once
    /// the limits are read the job is at the second team, so they're dropped and asked again there.
    func testTakesJobIsAskedAgainWhenTheJobsTeamBecomesKnown() throws {
        let engine = FakeEngine()
        engine.likeMolde()
        engine.staffWontTake = [601]
        GameRules.engine = engine
        defer { GameRules.engine = nil }
        let checks = GameChecks(club: ChosenClub(team: World.team, name: World.club, manager: 500))
        let people = [World.staff(601, name: "Coach A", job: "Coach", block: 6010, at: World.rivals),
                      World.staff(602, name: "Coach B", job: "Coach", block: 6020, at: World.rivals)]
        let limits = engine.limits
        engine.limits = nil
        checks.checkStaffJob(people, job: 2, level: 1)
        XCTAssertEqual(engine.staffJobsAsked.map(\.at), [FakeEngine.under19, FakeEngine.under19])
        XCTAssertEqual(checks.staffJobText(people[0], job: 2, level: 1), "No")

        engine.limits = limits
        engine.staffWontTake = []
        checks.checkStaffJob(people, job: 2, level: 1)
        let again = engine.staffJobsAsked.dropFirst(2)
        XCTAssertEqual(again.count, 2, "the U19's answers aren't the second team's")
        XCTAssertTrue(again.allSatisfy { $0.at == FakeEngine.secondTeam && $0.job == 2 })
        XCTAssertEqual(checks.staffJobText(people[0], job: 2, level: 1), "Yes", "FM's answer about the second team")

        engine.staffWontTake = [601]
        checks.checkStaffJob(people, job: 2, level: 1)
        XCTAssertEqual(engine.staffJobsAsked.count, 4, "kept while the team stays the same")
        XCTAssertEqual(checks.staffJobText(people[0], job: 2, level: 1), "Yes")
    }

    func testNoAnswerAboutTheJobIsNeverAYes() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        engine.staffJobUnanswered = [502]
        let answer = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(uids(answer), [503])
        XCTAssertTrue(answer["interest"]?.string?.contains("FM didn't answer for 1 of the people it was asked about") ?? false,
                      answer["interest"]?.text ?? "")
    }

    func testWhenFMCantBeAskedAboutTheJobItSaysWhatWouldJoinMeans() throws {
        let engine = FakeEngine()
        engine.staffJobAnswers = false
        let answer = try harness(engine).answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(Set(uids(answer)), [502, 503], "narrowed by who'd join only")
        XCTAssertTrue(answer.rowsByName.allSatisfy { $0["Takes job"] == .null })
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's first team. FM couldn't be asked whether "
                                     + "they'd take this job itself"), said)
        XCTAssertTrue(said.contains("Would join is FM's answer about the club and the team, not the job"), said)
        XCTAssertTrue(answer["not_available"]?.string?.contains("whether they'd take this job") ?? false)
        XCTAssertFalse(answer["status"]?.string?.contains("take the job") ?? true)
    }

    func testWantsJobSaysWhosePreferenceItIs() throws {
        let harness = harness()
        let analyst = try harness.answer("recommend_staff", ["role": "Recruitment Analyst", "only_join": false])
        XCTAssertEqual(analyst["wants_job_note"],
                       "Wants job is how keen they are to be a performance analyst: FM keeps no preference for recruitment analyst.")
        let physio = try harness.answer("recommend_staff", ["role": "Head Physio", "only_join": false])
        XCTAssertEqual(physio["wants_job_note"], "Wants job is how keen they are to be a physio: FM keeps one preference for physio and head physio.")
        XCTAssertNil(try harness.answer("recommend_staff", ["role": "Physio", "only_join": false])["wants_job_note"])
    }

    // MARK: Nationality

    /// Only candidates of that nationality, as search_staff's nation filter matches it, each with their nation, with Hidden
    /// attributes on and off. The club's own staff, whom the list is compared with, aren't filtered.
    func testANationKeepsOnlyThatNationsCandidates() throws {
        for hidden in [true, false] {
            let harness = harness(hidden: hidden)
            let staff = harness.source.database.staff
            staff.first { $0.uid == 503 }?.nation = "Freedonia"
            staff.first { $0.uid == 505 }?.nation = "Freedonia"
            let everyone = try harness.answer("recommend_staff", ["role": "Coach"])
            XCTAssertEqual(Set(uids(everyone)), [502, 503])
            XCTAssertEqual(everyone.columnNames.last, "Nation")
            XCTAssertEqual(everyone.rowsByName.first { $0["uid"] == 502 }?["Nation"], "Mockovia")
            XCTAssertEqual(everyone.columnNames.contains("FM stars"), hidden, "Hidden attributes is \(hidden ? "on" : "off")")

            let free = try harness.answer("recommend_staff", ["role": "Coach", "nation": "freedon"])
            XCTAssertEqual(uids(free), [503], "contains, ignoring case, and not the Freedonian who wouldn't come")
            XCTAssertTrue(free.rowsByName.allSatisfy { $0["Nation"] == "Freedonia" })
            XCTAssertTrue(free["head"]?.string?.hasPrefix("You have 1 coach;") ?? false, free["head"]?.text ?? "")
            XCTAssertEqual(uids(try harness.answer("recommend_staff", ["role": "Coach", "nation": "=Freedonia"])), [503])

            // A nation someone has, but nobody passes with it: the hint says the nation can go too.
            let young = try harness.answer("recommend_staff", ["role": "Coach", "nation": "Freedonia", "age_max": 40])
            XCTAssertTrue(uids(young).isEmpty)
            XCTAssertTrue(young["interest"]?.string?.hasPrefix("Nobody FM says would join Testing FC's first team") ?? false,
                          young["interest"]?.text ?? "")
            XCTAssertEqual(young["status"]?.string, "Nobody found with these settings - try a higher wage, another team level, wants_job "
                + "anyone, only_join false, or leave out nation.")
            let noNation = try harness.answer("recommend_staff", ["role": "Coach", "age_max": 40])
            XCTAssertFalse(noNation["status"]?.string?.contains("nation") ?? true, noNation["status"]?.text ?? "")

            let open = try harness.answer("recommend_staff", ["role": "Coach", "nation": "Freedonia", "only_join": false])
            XCTAssertEqual(uids(open), [505, 503], "everyone of that nation, best first, whether they'd come or not")
        }
    }

    /// A nation nobody in the save has, as Norway is in a Norwegian game, where FM says Norge, is refused, not answered as
    /// nobody who'd come. = is the exact name.
    func testANationNobodyHasIsRefused() throws {
        let harness = harness()
        for nation in ["Norway", "=Mock"] {
            let refused = try harness.refusal("recommend_staff", ["role": "Coach", "nation": .string(nation)])
            XCTAssertEqual(refused, "No member of staff in this save has a nationality matching \(nation). FM names nations in "
                + "the game's language: Norge, not Norway, in a Norwegian game. A Nation column shows how.")
            XCTAssertEqual(try harness.refusal("search_staff", ["nation": .string(nation)]), refused)
        }
        XCTAssertEqual(try harness.answer("search_staff", ["nation": "Mock", "age_max": 40])["found"], 0,
                       "a nation someone has, with nobody else passing, is an empty list")
    }

    /// A Freedonian coach ranked below 610 others who wouldn't come.
    private func addLateFreedonian(_ harness: Harness, _ engine: FakeEngine) {
        addCrowd(harness, engine)
        let late = World.staff(2000, name: "Late Freedonian", job: "Coach", block: 2000, at: World.rivals)
        late.nation = "Freedonia"
        late.stars = [2, 2, 2, 2, 2, 2, 1, 1, 1]
        late.prepare()
        harness.source.database.staff.append(late)
    }

    /// The nation is chosen before FM is asked, so the best 600 it's asked about are that nation's, and someone ranked
    /// below everyone else's first page, and the cap, is found.
    func testANationsCandidatesAreFoundBelowEveryoneElse() throws {
        let engine = FakeEngine()
        let harness = harness(engine)
        addLateFreedonian(harness, engine)
        let everyone = try harness.answer("recommend_staff", ["role": "Coach"])
        XCTAssertEqual(uids(everyone), [502, 503])
        XCTAssertEqual(engine.staffAsked.count, 600)
        XCTAssertFalse(engine.staffAsked.contains(2000), "ranked below the best 600")
        XCTAssertTrue(everyone["interest"]?.string?.contains("best 600") ?? false)

        // FM's answers last the session, so a new one.
        let nationEngine = FakeEngine()
        let nationHarness = self.harness(nationEngine)
        addLateFreedonian(nationHarness, nationEngine)
        let answer = try nationHarness.answer("recommend_staff", ["role": "Coach", "nation": "Freedonia"])
        XCTAssertEqual(uids(answer), [2000])
        XCTAssertEqual(nationEngine.staffAsked, [2000], "FM is asked about that nation's candidates and nobody else")
        let said = answer["interest"]?.string ?? ""
        XCTAssertTrue(said.hasPrefix("Everyone listed is someone FM says would join Testing FC's first team and take the job of coach."), said)
        XCTAssertFalse(said.contains("best 600"), "one Freedonian is nowhere near the cap: \(said)")

        // The cap with a nation: the hint names what else narrows it.
        let crowdEngine = FakeEngine()
        let crowdHarness = self.harness(crowdEngine)
        addCrowd(crowdHarness, crowdEngine)
        let crowd = try crowdHarness.answer("recommend_staff", ["role": "Coach", "nation": "Mockovia"])
        XCTAssertEqual(crowdEngine.staffAsked.count, 600)
        XCTAssertTrue(crowd["interest"]?.string?.hasSuffix("so there may be more further down: a lower wage_max or an age_max reaches others.")
                      ?? false, crowd["interest"]?.text ?? "")
    }
}
