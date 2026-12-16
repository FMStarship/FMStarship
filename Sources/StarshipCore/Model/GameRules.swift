import Foundation

public struct SeasonStats {
    public var apps = 0, starts = 0, subs = 0, minutes = 0, goals = 0, assists = 0
    public var rating = 0.0
    public var playerOfTheMatch = 0, yellow = 0, red = 0, cleanSheets = 0, conceded = 0
    public var xG = 0.0, xA = 0.0
    public var passPercent = 0, shotsOnTargetPercent = 0, tacklePercent = 0
    public var tackles = 0, dribbles = 0, fouls = 0, fouled = 0
    public init() {}
}

/// One of FM's own stats of a player's performance, from the same stats as `SeasonStats`, named as FM names it. A count, a
/// percentage of attempts that succeeded, a distance in kilometres or expected assists.
public enum PlayerStat: String, CaseIterable, Sendable {
    case headersAttempted = "Aerial challenges attempted"
    case headersWon = "Headers won"
    case headersWonPercent = "Headers won %"
    case passesAttempted = "Passes attempted"
    case passesCompleted = "Passes completed"
    case passCompletion = "Pass completion %"
    case progressivePasses = "Progressive passes"
    case keyPasses = "Key passes"
    case clearCutChances = "Clear cut chances created"
    case tacklesAttempted = "Tackles attempted"
    case tacklesCompleted = "Tackles completed"
    case tackleCompletion = "Tackle completion %"
    case interceptions = "Interceptions"
    case dribbles = "Dribbles made"
    case shots = "Shots"
    case shotsOnTarget = "Shots on target"
    case shotsOnTargetPercent = "Shots on target %"
    case distance = "Distance covered (km)"
    case possessionLost = "Possession lost"
    case possessionWon = "Possession won"
    case expectedAssists = "Expected assists"
    case clearances = "Clearances"
    case blocks = "Blocks"
    case foulsMade = "Fouls made"
    case foulsAgainst = "Fouls against"

    public var name: String { rawValue }

    /// The stat whose attempts a percentage is of: FM gives one only when there were any.
    public var attempts: PlayerStat? {
        switch self {
        case .headersWonPercent: return .headersAttempted
        case .passCompletion: return .passesAttempted
        case .tackleCompletion: return .tacklesAttempted
        case .shotsOnTargetPercent: return .shots
        default: return nil
        }
    }

    public var isPercentage: Bool { attempts != nil }

    /// FM keeps these only for outfield players. A goalkeeper's same stats hold his saves and penalties instead, and FM's own
    /// player stats leave them out for him.
    public var outfieldOnly: Bool {
        switch self {
        case .headersAttempted, .headersWon, .headersWonPercent, .tacklesAttempted, .tacklesCompleted, .tackleCompletion, .clearances, .blocks:
            return true
        default:
            return false
        }
    }

    /// FM keeps a player's outfield-only stats as a goalkeeper's when his goalkeeping rating is 15 or more, as its own player
    /// stats ask.
    public static func goalkeeper(_ player: Player) -> Bool { (player.pos.first ?? 0) >= 15 }
}

/// A player's season in one of FM's stats scopes, as FM's own stats give it: his minutes, and FM's total and FM's figure per
/// 90 minutes for each stat asked for. A stat FM has no figure for is missing: a percentage of no attempts, a per-90 figure
/// FM leaves at 0 for a player with a total, as it does for distance under 90 minutes, and an outfield-only stat for a
/// goalkeeper. Percentages have no per-90 figure.
public struct PlayerStatLine {
    public var minutes: Int
    public var totals: [PlayerStat: Double] = [:]
    public var per90: [PlayerStat: Double] = [:]

    public init(minutes: Int, totals: [PlayerStat: Double] = [:], per90: [PlayerStat: Double] = [:]) {
        self.minutes = minutes
        self.totals = totals
        self.per90 = per90
    }

    /// The line from FM's answers: `total` asks FM for a stat's total or percentage, and `per90` for FM's per-90 figure, nil
    /// where FM's player stats show none, which is then worked out: the total × 90 / minutes. With no minutes nothing is asked: he hasn't played. Each
    /// stat is asked for once.
    public static func read(minutes: Int, goalkeeper: Bool, stats: [PlayerStat], total: (PlayerStat) throws -> Double,
                            per90: (PlayerStat) throws -> Double?) rethrows -> PlayerStatLine {
        var line = PlayerStatLine(minutes: minutes)
        guard minutes > 0 else { return line }
        var asked: [PlayerStat: Double] = [:]
        func value(_ stat: PlayerStat) throws -> Double {
            if let known = asked[stat] { return known }
            let found = try total(stat)
            asked[stat] = found
            return found
        }
        for stat in stats where !(goalkeeper && stat.outfieldOnly) && line.totals[stat] == nil {
            if let attempts = stat.attempts {
                if try value(attempts) > 0 { line.totals[stat] = try value(stat) }
                continue
            }
            let figure = try value(stat)
            line.totals[stat] = figure
            if let fm = try per90(stat) {
                // FM's 0 beside a total is FM giving no figure, as it does for distance under 90 minutes.
                if fm != 0 || figure == 0 { line.per90[stat] = fm }
            } else {
                line.per90[stat] = figure * 90 / Double(minutes)
            }
        }
        return line
    }
}

/// One role on a player's profile: stars are stored as half-stars, as FM does.
public struct RoleRow {
    public var role: String
    public var outOfPossession: Bool
    public var minHalfStars: Int
    public var maxHalfStars: Int
    public var rating: Int
    public init(role: String, outOfPossession: Bool, minHalfStars: Int, maxHalfStars: Int, rating: Int) {
        self.role = role
        self.outOfPossession = outOfPossession
        self.minHalfStars = minHalfStars
        self.maxHalfStars = maxHalfStars
        self.rating = rating
    }
}

/// How keen a player is to join, in the words of FM's recruitment search. Anything from Doubtful up would join,
/// though the less keen may want more money.
public enum JoinInterest: Int, Comparable, Sendable {
    case notInterested, doubtful, persuadable, interested

    /// FM's own join score, cut where FM's score bands are and where its recruitment search splits them.
    public init(score: Int32) {
        switch score {
        case 10_000...: self = .interested
        case 5_000...: self = .persuadable
        case (-2_000)...: self = .doubtful
        default: self = .notInterested
        }
    }

    public var wouldJoin: Bool { self != .notInterested }

    public var text: String {
        switch self {
        case .interested: return "Interested"
        case .persuadable: return "Persuadable"
        case .doubtful: return "Doubtful"
        case .notInterested: return "Not interested"
        }
    }

    public static func < (lhs: JoinInterest, rhs: JoinInterest) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// FM's staff rule asked about one job: it takes it, it turns it down, or it answered without weighing the job up at all,
/// which it does for a whole club in some game modes. Not asked is no answer about the job, and asking again gives the same.
public enum StaffJobAnswer: Equatable {
    case takes, refuses, notAsked
}

/// One of a club's teams as FM's staff rule finds it for a level: the team and its type, as `Names.squadName` names it. An
/// object of 0 is no team at that level.
public struct TeamAtLevel: Equatable {
    public var object: Int64
    public var type: Int

    public init(object: Int64, type: Int) {
        self.object = object
        self.type = type
    }

    /// Would join as a list of the teams FM said yes for, in level order, each team once: "First team, U19". `answers` are
    /// FM's answers at its three levels and `teams` the team each was about; without the teams, FM's own level names.
    public static func joinText(answers: [Bool], teams: [TeamAtLevel?]?) -> String {
        var names: [String] = [], seen: Set<Int64> = []
        for (level, yes) in answers.enumerated() where yes {
            guard let teams, level < teams.count, let team = teams[level], team.object != 0 else {
                names.append(["First team", "Reserves", "Youth"][min(level, 2)])
                continue
            }
            if seen.insert(team.object).inserted { names.append(level == 0 ? "First team" : Names.squadName(team.type)) }
        }
        return names.isEmpty ? "No" : names.joined(separator: ", ")
    }
}

/// The features that FM Starship gets by running the game's own code on a copy of its memory.
/// Everything here is optional: a nil engine or a nil answer means "not available on this build",
/// and the app must show that rather than a guess.
public protocol GameRulesEngine: AnyObject {
    var supportsInjuryDays: Bool { get }
    func interest(player: Player, team: Int64) -> (transfer: JoinInterest, loan: JoinInterest)?
    func staffInterest(staff: Staff, team: Int64, level: Int) -> Bool?
    /// Whether `staffJobInterest` can be asked on this build.
    var supportsStaffJobInterest: Bool { get }
    /// `staffInterest` asked about one job, `job` from `Names.jobs`, at one of the club's teams, `at`, instead of the job and
    /// team FM picks for the person itself. Nil when the call failed.
    func staffJobInterest(staff: Staff, team: Int64, job: Int, at: Int64) -> StaffJobAnswer?
    /// The team `staffInterest` asks about at `level`. Nil when it can't be told.
    func staffLevelTeam(team: Int64, level: Int) -> TeamAtLevel?
    func preferredJob(staff: Staff) -> Int?
    func jobPreferences(staff: Staff) -> [UInt8]?
    func roleRows(player: Player, team: Int64) -> [RoleRow]?
    func seasonStats(player: Player, season: Int) -> SeasonStats?
    /// FM's own `stats` for one player in one stats scope, as `seasonStats`. Nil when FM's stats didn't answer.
    func playerStats(player: Player, season: Int, stats: [PlayerStat]) -> PlayerStatLine?
    func form(player: Player) -> String?
    func injuryReturnDays(player: Player) -> Int?
    /// The player's recent matches, from the same record as `form`.
    func matchHistory(player: Player) -> MatchHistory?
    /// Condition and sharpness as FM's own getters give them today.
    func fitness(player: Player) -> Fitness?
    /// Whether he's home-grown for his club, by FM's own tests. Nil for a player with no club.
    func homeGrown(player: Player) -> HomeGrown?
    /// FM's `GAME_DISCIPLINE`, which holds its disciplinary rule sets by rules index. Nil where it isn't found.
    var discipline: Int64? { get }
    /// FM's own answer for one rule set: how many more yellow cards bring a ban, and how long. `bookingCount` is the
    /// player's `MacLayout.BookingCount` under it as FM's memory holds it now, or nil for a player with none yet.
    func nextBan(rules: Int, bookingCount: [UInt8]?) -> NextBan?
    /// FM's names for its squad-rule types, by type, from its own table: a few types have two. Nil where the table isn't
    /// found or doesn't read back as one.
    var squadRuleTypes: [Int: [String]]? { get }
    /// FM's names for a squad rule's direction, by its value: less_than, equals and more_than. Nil where they aren't found.
    var squadRuleDirections: [Int: String]? { get }
    /// FM's own value for one player under one squad-rule type, 0 or 1 for the types checked: whether he counts toward the
    /// rule for `team` in the competition `competition` (its `db::COMP`) of squad-selection group `group`. Nil when the call
    /// doesn't finish.
    func squadRuleValue(player: Player, type: Int, team: Int64, group: Int, competition: Int64) -> Int?
}

extension GameRulesEngine {
    public var supportsStaffJobInterest: Bool { false }
    public func staffJobInterest(staff: Staff, team: Int64, job: Int, at: Int64) -> StaffJobAnswer? { nil }
    public func staffLevelTeam(team: Int64, level: Int) -> TeamAtLevel? { nil }
    public func matchHistory(player: Player) -> MatchHistory? { nil }
    public func playerStats(player: Player, season: Int, stats: [PlayerStat]) -> PlayerStatLine? { nil }
    public func fitness(player: Player) -> Fitness? { nil }
    public func homeGrown(player: Player) -> HomeGrown? { nil }
    public var discipline: Int64? { nil }
    public func nextBan(rules: Int, bookingCount: [UInt8]?) -> NextBan? { nil }
    public var squadRuleTypes: [Int: [String]]? { nil }
    public var squadRuleDirections: [Int: String]? { nil }
    public func squadRuleValue(player: Player, type: Int, team: Int64, group: Int, competition: Int64) -> Int? { nil }
}

public enum GameRules {
    public static var engine: GameRulesEngine?
}
