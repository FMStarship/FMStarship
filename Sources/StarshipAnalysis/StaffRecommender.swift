import Foundation
import StarshipCore

public struct StaffSearchOptions {
    public var role: StaffRole
    /// The "For your" level, used by club-wide roles; a level tab overrides it.
    public var level: Int
    /// Index into `StaffRecommender.areaChoices`; 0 is "Best three areas". Only coaches use it.
    public var area: Int
    /// The boxes as typed: thousands in the shown wage period, and an age.
    public var maxWage: String
    public var maxAge: String
    /// Index into `StaffRecommender.keenChoices`.
    public var keen: Int
    public var onlyJoin: Bool
    /// Only the candidates this keeps, such as the MCP's nation filter, before they're ranked and FM is asked about them.
    /// The app's screen leaves it out. The club's own staff, whom the list is compared with, are never filtered.
    public var candidates: ((Staff) -> Bool)?

    public init(role: StaffRole = StaffRoles.all[0], level: Int = 0, area: Int = 0, maxWage: String = "", maxAge: String = "",
                keen: Int = 0, onlyJoin: Bool = true) {
        self.role = role
        self.level = level
        self.area = area
        self.maxWage = maxWage
        self.maxAge = maxAge
        self.keen = keen
        self.onlyJoin = onlyJoin
    }
}

/// The best people for one backroom job: `RecommendStaffForm`.
public struct StaffRecommender {
    public static let levelLabel = "For your"
    public static let areaLabel = "Area"
    public static let maxWageLabel = "Wage up to"
    public static let maxAgeLabel = "Age up to"
    public static let keenLabel = "Wants the job"
    public static let reviewButton = "Review my staff"
    public static let saveButton = "Save as FM shortlist"
    public static let keenChoices = ["Open to it (10+)", "Keen (15+)", "Favourite job", "Anyone"]
    public static let areaChoices = ["Best three areas"] + StaffRoles.outfield.map { Names.areasLong[$0] }

    private static let wanted = 25
    private static let unfiltered = 50
    private static let batchSize = 48
    /// How many of a batch's joiners are asked about the job at once.
    private static let jobChunk = 8
    private static let boardJobs: Set<String> = ["Chairperson", "Owner", "Director", "Managing Director", "President"]

    private let session: AnalysisSession
    public let limits: StaffLimits?
    public let levelNames: [String]

    public init(session: AnalysisSession) {
        self.session = session
        limits = StaffLimits.read(team: session.club.team)
        levelNames = StaffRoles.levelNames(limits)
    }

    public var title: String { "Recommended staff for \(session.club.name) - FM Starship" }
    public func shortlistName(_ role: StaffRole) -> String { "Staff - " + role.name }
    public var maxWagePlaceholder: String {
        let units = session.display.units
        return "\(units.symbol)K \(units.wageSuffix)"
    }

    /// The max-wage box starts at the wage room.
    public var startingMaxWage: String {
        guard let room = session.budget?.wageRoom, room > 0 else { return "" }
        let units = session.display.units
        return NetFormat.fixed(units.wageValue(room) * units.perPound / 1000, min: 0, max: 1, truncating: true)
    }

    /// `startingMaxWage` as the amount it caps the search at, such as "£12,300 p/w". Empty when there's no cap.
    public var startingMaxWageText: String {
        guard let thousands = parseInvariantDouble(startingMaxWage) else { return "" }
        let units = session.display.units, amount = thousands * 1000
        let number = amount >= 1_000_000 ? NetFormat.fixed(amount / 1_000_000, min: 0, max: 2, truncating: true) + "M"
            : NetFormat.groupedMoney(amount)
        return units.symbol + number + " " + units.wageSuffix
    }

    public var keenEnabled: Bool { GameRules.engine != nil }
    public var onlyJoinEnabled: Bool { session.checks.canCheckStaffInterest }
    /// Whether FM can also say if each one would take `role`'s job at `level`: the Takes job column. It needs the team the job
    /// is at, which without the board's limits is FM's own team at that level.
    public func jobCheckEnabled(role: StaffRole, level: Int) -> Bool {
        StaffRecommender.jobQuestion(role: role, level: level).map { session.checks.canCheckStaffJob(level: $0.level) }
            ?? session.checks.canCheckStaffJob
    }
    public var onlyJoinTitle: String {
        onlyJoinEnabled ? "Only staff who'd join" : "Only staff who'd join (needs you as the club's manager)"
    }

    /// One tab per role, leaving out team levels the club doesn't have.
    public var tabs: [(title: String, role: StaffRole)] {
        StaffRoles.all.compactMap { role in
            if role.level > 0, let limits, limits.teamFor(role.level) < 0 { return nil }
            return (role.level > 0 ? "\(levelNames[role.level]) \(role.name)" : role.name, role)
        }
    }

    /// What FM is asked about the job itself: its number for the job, and the team level it's at. A job that belongs to a
    /// team is at the level asked for; any other is the club's, which FM places with the first team. Nil for a job FM has
    /// no number for.
    public static func jobQuestion(role: StaffRole, level: Int) -> (job: Int, level: Int)? {
        StaffRoles.jobCode(role.name).map { ($0, role.teamJob >= 0 ? level : 0) }
    }

    /// Whether Would join at `level` is about the team `role`'s job is at. A club-wide job isn't at a team, so Would join at
    /// the level asked for is used as it is; a team's job goes by `GameChecks.wouldJoinFits`.
    public func wouldJoinFits(role: StaffRole, level: Int) -> Bool {
        role.teamJob < 0 || session.checks.wouldJoinFits(level: level)
    }

    /// For `role` at `level`, what Would join is about, when FM's staff search finds another team there than the one named
    /// here, as for Molde, whose reserves level is its U19 and not Molde 2; nil when it's the same team, and for a club-wide
    /// job. `listedByJob` is whether the list went by Takes job, as `AnalysisTable.jobChecked` says.
    public func levelNote(role: StaffRole, level: Int, listedByJob: Bool) -> String? {
        guard levelNames.indices.contains(level), !wouldJoinFits(role: role, level: level) else { return nil }
        let named = "your \(levelNames[level])", levelWord = level == 1 ? "reserves" : "youth"
        var note = "FM's staff search has no level for \(named): "
        if let asked = session.checks.levelTeamName(level: level) {
            note += "its \(levelWord) answer is for your \(asked), so Would join names the \(asked)."
        } else {
            note += "it finds no team at its \(levelWord) level, so its answer there is always No."
        }
        let question = StaffRecommender.jobQuestion(role: role, level: level)
        if listedByJob {
            note += " Takes job is FM's rule asked about the job where it is, as FM weighs it when you offer it, and the list goes "
                + "by that, among people FM says would join your first team."
        } else if let question, session.checks.staffJobNotWeighed(job: question.job, level: question.level) {
            note += " FM answers without weighing up the job for your club, so Takes job is empty and nothing here says who'd join "
                + "\(named)."
        } else if let question, session.checks.canCheckStaffJob(level: question.level) {
            note += " Takes job is FM's rule asked about the job where it is, as FM weighs it when you offer it."
        } else {
            note += " FM can't be asked about the job there, so nothing here says who'd join \(named)."
        }
        return note
    }

    /// Whose preference Wants job is for this job, when it isn't the job's own.
    public func wantsJobNote(_ role: StaffRole) -> String? {
        keenEnabled ? StaffRoles.preferenceNote(role.name) : nil
    }

    /// The area box only shows for coaches.
    public func showsArea(_ role: StaffRole) -> Bool { role.name == "Coach" }

    /// The level box follows a level tab and can only be changed on club-wide roles.
    public func levelEnabled(_ role: StaffRole) -> Bool { role.level < 0 }

    /// `SelectRole`, as used when Review my staff sends someone here to look for a replacement.
    public func select(role: StaffRole, level: Int, in options: StaffSearchOptions) -> StaffSearchOptions {
        var options = options
        options.role = role
        if role.level < 0 { options.level = min(max(level, 0), 2) }
        return options
    }

    private func levelText(_ level: Int) -> String {
        level > 0 && levelNames.indices.contains(level) ? levelNames[level] : "first team"
    }

    private func free(_ places: Int) -> String {
        places <= 0 ? "no places free - you'd have to let someone go or ask the board for more staff" : "\(places) free"
    }

    private func boardNote(role: StaffRole, level: Int) -> String {
        if role.limitIndex >= 0, let limits {
            let allowed = limits.allowedCount(role.limitIndex), current = limits.currentCount(role.limitIndex)
            let who = allowed == 1 ? role.name.lowercased() : StaffRoles.plural(role.name)
            return " - the board allows \(allowed) \(who), \(current) in post (\(free(allowed - current)))"
        }
        guard role.teamJob >= 0, let limits else { return "" }
        let team = limits.teamFor(level)
        guard let places = limits.count(team: team, job: role.teamJob) else { return "" }
        let your = "your " + levelText(level)
        if !places.shared {
            let who = places.allowed == 1 ? role.name.lowercased() : StaffRoles.plural(role.name)
            return " - the board allows \(places.allowed) \(who) at \(your), \(places.current) in post (\(free(places.allowed - places.current)))"
        }
        let assistants = limits.count(team: team, job: StaffLimits.assistant)?.shared == true ? ", assistant managers" : ""
        return " - coaching places at \(your) (coaches, goalkeeping and fitness coaches\(assistants)): \(places.current) of \(places.allowed) filled (\(free(places.allowed - places.current)))"
    }

    /// The attributes that matter most for the job, each as FM shows it: its word or its number.
    private func keyAttributes(_ x: Staff, role: StaffRole) -> String {
        let style = session.db.staffAttributes
        func v(_ name: String) -> String { style.text(x, name) }
        let jpa = "JPA \(v("Judging Player Ability"))", jpp = "JPP \(v("Judging Player Potential"))"
        switch role.name {
        case "Coach":
            return StaffRoles.outfield.map { ($0, StaffRoles.star(x, $0)) }
                .stableSorted { $0.1 > $1.1 }.prefix(3)
                .map { "\(Names.areas[$0.0]) \(NetFormat.fixed($0.1, min: 1, max: 1))★" }
                .joined(separator: ", ")
        case "Set Piece Coach":
            let stars = NetFormat.fixed(StaffRoles.star(x, 8), min: 1, max: 1)
            return "Set Pieces \(stars)★, Discipline \(v("Level Of Discipline")), Motivating \(v("Motivating"))"
        case "Director of Football":
            return "\(jpa), \(jpp), Neg \(v("Negotiating")), JSA \(v("Judging Staff Ability"))"
        case "Technical Director":
            return "JSA \(v("Judging Staff Ability")), \(jpa), \(jpp)"
        case "Loan Manager":
            return "Neg \(v("Negotiating")), Man \(v("Man Management")), \(jpa), \(jpp)"
        case "Goalkeeping Coach", "Fitness Coach":
            return "Discipline \(v("Level Of Discipline")), Motivating \(v("Motivating"))"
        case "Manager":
            return "Tac \(v("Tactical Knowledge")), Man \(v("Man Management")), Mot \(v("Motivating")), Youngsters \(v("Working With Youngsters"))"
        case "Assistant Manager":
            return "Tac \(v("Tactical Knowledge")), Man \(v("Man Management")), \(jpa), Mot \(v("Motivating"))"
        case "Physio", "Head Physio":
            return "Physio \(v("Physiotherapy")), Sports Sci \(v("Sports Science"))"
        case "Sports Scientist", "Head of Sports Science":
            return "Sports Sci \(v("Sports Science")), Physio \(v("Physiotherapy"))"
        case "Scout", "Chief Scout", "Recruitment Analyst":
            return "\(jpa), \(jpp), Data \(v("Analysing Data"))"
        case "Performance Analyst", "Head Performance Analyst":
            return "Data \(v("Analysing Data")), Tac \(v("Tactical Knowledge"))"
        default:
            return "Youngsters \(v("Working With Youngsters")), \(jpp)"
        }
    }

    public func columns(for role: StaffRole) -> [TableColumn] {
        [
            TableColumn("Name", 18), TableColumn("Age", 5), TableColumn("Job now", 15), TableColumn("Club", 15),
            TableColumn(role.stars ? "Stars" : "Score", 7), TableColumn("FM stars", 7), TableColumn("Key attributes", 20),
            TableColumn("Wage", 8), TableColumn("Wants job", 12), TableColumn("Prefers", 15), TableColumn("Would join", 12),
            TableColumn("Takes job", 8), TableColumn("vs your best", 8),
        ]
    }

    /// `head` is the line about the people you already have. Nil when cancelled. `wanted` is how many to find and `deepest`
    /// how far down the ranking to look; the screen leaves both out.
    public func find(_ options: StaffSearchOptions, wanted: Int? = nil, deepest: Int? = nil, isCancelled: () -> Bool = { false },
                     status: (String) -> Void = { _ in }) -> AnalysisTable? {
        let role = options.role
        let club = session.club.name
        let checks = session.checks
        let units = session.display.units
        let area = options.area > 0 ? StaffRoles.outfield[options.area - 1] : -1
        let level = role.level >= 0 ? role.level : options.level
        let join = options.onlyJoin && onlyJoinEnabled
        let preference = StaffRoles.preferenceIndex(role.name)
        let question = StaffRecommender.jobQuestion(role: role, level: level)

        // A job that belongs to one team, such as assistant manager, counts only that team's: the reserves' assistant isn't
        // the first team's. Club-wide jobs count everyone at the club. Teams go by level, as in Staff review, so it works
        // without the board's limits, and a squad that's empty or not known counts as the first team.
        let teamLevel = role.teamJob >= 0 && levelNames.indices.contains(level) ? level : nil
        let mine = session.db.staff.filter {
            $0.clubFull == club && role.jobs.contains($0.job) && (teamLevel == nil || StaffReview.levelOf($0.squad) == teamLevel)
        }
        let best = mine.map { role.score($0, area: area) }.max() ?? 0

        var table = AnalysisTable(columns: columns(for: role))
        let note = boardNote(role: role, level: level)
        if let first = mine.stableSorted(by: { role.score($0, area: area) > role.score($1, area: area) }).first {
            let who = mine.count == 1 ? role.name.lowercased() : StaffRoles.plural(role.name)
            let score = StaffRoles.scoreText(best, stars: role.stars)
            table.head = "You have \(mine.count) \(who)\(note); your best: \(first.name) (\(score)). Ranked by \(role.basis)."
        } else {
            table.head = "You have no \(role.name.lowercased())\(note). Ranked by \(role.basis)."
        }

        status(join ? "Finding staff who'd join you..." : "Finding staff...")
        guard let found = search(options, wanted: wanted ?? StaffRecommender.wanted, deepest: deepest, isCancelled: isCancelled) else {
            return nil
        }
        let shown = found.people
        table.interestChecked = found.interestChecked
        table.jobChecked = found.jobChecked
        table.stoppedAtDeepest = found.stoppedAtDeepest

        for x in shown {
            let score = role.score(x, area: area)
            let want = preference >= 0 ? checks.wantsJob(x, preference: preference) : nil
            table.rows.append(TableRow(cells: [
                x.name,
                x.age >= 0 ? "\(x.age)" : "",
                x.job.isEmpty ? "Unemployed" : x.job,
                x.club.isEmpty ? "-" : x.club,
                StaffRoles.scoreText(score, stars: role.stars),
                want.map { NetFormat.fixed(Double(Names.fmStars($0, x.ca)) / 2, min: 1, max: 1) + "★" } ?? "",
                keyAttributes(x, role: role),
                x.club.isEmpty ? "to agree" : units.wageText(x.wage),
                want.map { "\($0) - \(Names.keenness($0))" } ?? "",
                checks.preferredJob(x),
                checks.staffText(x),
                question.map { checks.staffJobText(x, job: $0.job, level: $0.level) } ?? "",
                mine.isEmpty ? "new" : NetFormat.signedOneDecimal(score - best),
            ], person: x))
        }

        if shown.isEmpty {
            table.status = "Nobody found with these settings - try a higher wage, another team level, 'Anyone' for wanting the job, or untick 'Only staff who'd join'."
        } else {
            let team = role.level > 0 ? levelNames[role.level] + " " : ""
            var who = ""
            if join && found.interestChecked {
                if !wouldJoinFits(role: role, level: level) {
                    who = " who'd take the job"
                } else {
                    who = role.level > 0 ? " who'd join you" : " who'd join your \(levelText(level))"
                    if found.jobChecked { who += " and take the job" }
                }
            }
            table.status = "The best \(shown.count) for \(team)\(role.name.lowercased())\(who), best first. Double-click for the full profile."
        }
        // Not `fit`: FM stars come from CA, but "vs your best" here is the role score, which CA plays no part in.
        return session.display.showsAbility ? table : table.removing(["FM stars"])
    }

    /// The best people for a job, best first, who pass the options. Nil when cancelled. Only those scoring
    /// `atLeast` or more count, and nobody in `excluding`, by FM's database index; `deepest` stops a job nobody wants reading the
    /// whole world.
    /// `stoppedAtDeepest` is true when it did, short of `wanted`. With only staff who'd join, `jobChecked` is true when FM
    /// was also asked whether they'd take this job, and only those it says would are listed.
    func search(_ options: StaffSearchOptions, wanted: Int, atLeast: Double? = nil, excluding: Set<UInt32> = [], deepest: Int? = nil,
                isCancelled: () -> Bool = { false }) -> (people: [Staff], interestChecked: Bool, jobChecked: Bool, stoppedAtDeepest: Bool)? {
        let role = options.role
        let club = session.club.name
        let checks = session.checks
        let units = session.display.units
        let area = options.area > 0 ? StaffRoles.outfield[options.area - 1] : -1
        let level = role.level >= 0 ? role.level : options.level
        let join = options.onlyJoin && onlyJoinEnabled
        let maxWage = units.wageLimit(options.maxWage)
        let maxAge = parseInvariantInt(options.maxAge)
        let preference = StaffRoles.preferenceIndex(role.name)
        let minWant = keenEnabled && preference >= 0 ? [10, 15, 20, 0][min(max(options.keen, 0), 3)] : 0

        var pool = session.db.staff.filter {
            $0.block != 0 && $0.clubFull != club && !StaffRecommender.boardJobs.contains($0.job) && !excluding.contains($0.index)
        }
        pool = pool.filter { role.inPool(job: $0.club.isEmpty ? "" : $0.job) }
        if let maxWage { pool = pool.filter { !(Double($0.wage) > maxWage) } }
        if let maxAge { pool = pool.filter { $0.age >= 0 && $0.age <= maxAge } }
        if let candidates = options.candidates { pool = pool.filter(candidates) }
        let scored: [(staff: Staff, score: Double)] = pool.map { ($0, role.score($0, area: area)) }
        var ranked = scored.filter { $0.score > 0 && $0.score >= atLeast ?? 0 }
            .stableSorted { a, b in a.score != b.score ? a.score > b.score : a.staff.ca > b.staff.ca }
            .map(\.staff)
        let cut = deepest.map { ranked.count > $0 } ?? false
        if let deepest { ranked = Array(ranked.prefix(deepest)) }
        // Lazy: asking the game how keen someone is costs real time, and only the top of the list gets read.
        let keen = ranked.lazy.filter { person in
            guard minWant > 0, let want = checks.wantsJob(person, preference: preference) else { return true }
            return want >= minWant
        }

        func unfiltered(_ count: Int) -> [Staff] { Array(keen.prefix(count)) }
        guard join else {
            let count = max(wanted, StaffRecommender.unfiltered), people = unfiltered(count)
            return (people, !options.onlyJoin || onlyJoinEnabled, false, cut && people.count < count)
        }
        let question = StaffRecommender.jobQuestion(role: role, level: level).flatMap { checks.canCheckStaffJob(level: $0.level) ? $0 : nil }
        // Where FM's staff search finds another team at this level than the one named here, its Would join there is about that
        // team, so it isn't used: the list goes by Takes job at the team the job is at, among people FM says would join the
        // first team (FM's own job pick, which every level starts with, can turn someone down whatever the job, and every
        // other level makes the first team's checks and more). Without Takes job the list can't be narrowed to who'd join.
        let fits = wouldJoinFits(role: role, level: level)
        func notNarrowed() -> (people: [Staff], interestChecked: Bool, jobChecked: Bool, stoppedAtDeepest: Bool) {
            let people = unfiltered(StaffRecommender.unfiltered)
            return (people, false, false, cut && people.count < StaffRecommender.unfiltered)
        }
        if !fits && question == nil { return notNarrowed() }
        // False once FM answers without weighing the job up, which it does for a whole club: then it's who'd join alone.
        var asksJob = question != nil
        var shown: [Staff] = [], joiners: [Staff] = []
        for batch in keen.chunked(StaffRecommender.batchSize) {
            if isCancelled() { return nil }
            guard checks.checkStaff(batch: batch, isCancelled: isCancelled) else {
                let people = unfiltered(StaffRecommender.unfiltered)
                return (people, false, false, cut && people.count < StaffRecommender.unfiltered)
            }
            let joining = batch.filter { person in
                checks.staffKnown(person).map { $0.wouldJoin(level: fits ? level : 0) } == true
            }
            joiners += joining
            if let question, asksJob {
                // In rank order, a few at a time, stopping at `wanted`: each question is one more of FM's rules. Someone FM
                // didn't answer for about the job is left out, as for who'd join: no answer is never a yes.
                for chunk in joining.chunked(StaffRecommender.jobChunk) {
                    checks.checkStaffJob(Array(chunk), job: question.job, level: question.level, isCancelled: isCancelled)
                    let answers = chunk.map { checks.staffJobKnown($0, job: question.job, level: question.level) }
                    if answers.contains(.notAsked) {
                        asksJob = false
                        break
                    }
                    for (person, answer) in zip(chunk, answers) where answer == .takes {
                        shown.append(person)
                        if shown.count >= wanted { return (shown, true, true, false) }
                    }
                }
            }
            if !asksJob {
                if !fits { return notNarrowed() }
                shown = Array(joiners.prefix(wanted))
                if shown.count >= wanted { return (shown, true, false, false) }
            }
        }
        return isCancelled() ? nil : (shown, true, asksJob, cut)
    }

    /// The options Recommended staff opens with, so an overview's pick is that screen's top row.
    func startingOptions(role: StaffRole, level: Int, area: Int = -1) -> StaffSearchOptions {
        let areaIndex = StaffRoles.outfield.firstIndex(of: area).map { $0 + 1 } ?? 0
        return StaffSearchOptions(role: role, level: level, area: areaIndex, maxWage: startingMaxWage)
    }
}
