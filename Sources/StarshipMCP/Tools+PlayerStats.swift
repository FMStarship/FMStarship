import Foundation
import StarshipAnalysis
import StarshipCore
import StarshipSearch

/// Players' performance stats this season, from FM's own stats of each player's season: passes, headers, tackles, distance
/// and the rest, per 90 minutes or in total, in one competition or the club total. Nothing in them is hidden in FM: they're
/// on its player stats.
extension Toolbox {
    /// FM's stats scopes by the name player_stats takes.
    static let statCompetitions: [(name: String, scope: Int)] = [("all", RulesEngine.clubTotal), ("league", RulesEngine.league),
                                                                 ("cup", RulesEngine.cup), ("continental", RulesEngine.continental)]
    /// The most players a league's ranking asks FM about. Every stat of 2,330 players took 0.24 s on 27.2.0.
    static let rankingCap = 3_000

    static let playerStatsNote = "Each player's season so far, from FM's own stats as its player stats screen has them. all is "
        + "FM's club total: league, cup and continental matches together, at the club he plays for now (his loan club while on "
        + "loan); league, cup and continental are FM's split of it, which doesn't name the cup or continental competition. "
        + "Friendlies and internationals aren't in any. So a player is listed under the club he plays for now, in his squad "
        + "there: a loanee under his loan club, and squad On loan lists the club's own players out on loan, with the club "
        + "they're at. Per 90 is FM's own figure per 90 minutes of his minutes in that competition; FM has none of its own for "
        + "tackles attempted and fouls, so those are the total × 90 / minutes, which is what FM's own figures come to. A "
        + "percentage is of attempts and is the same in totals and per 90, empty when there were no attempts. Distance covered "
        + "is in kilometres; FM gives no distance per 90 under 90 minutes, so that's empty then. Tackles completed is FM's "
        + "tackles won. Clear cut chances created are FM's chances created: its Chances created per 90 minutes is that per 90. "
        + "Expected assists is FM's xA. A goalkeeper (FM's goalkeeping rating 15 or more) has no headers, tackles, clearances or "
        + "blocks: FM keeps his saves and penalties in those stats and leaves them out of his. Empty stats with 0 minutes: he "
        + "hasn't played in it. \"not available\": FM's stats didn't answer for him, which isn't 0. Not here: FM's other player "
        + "stats, such as pressures, crosses and expected goals, which haven't been checked for this."

    func playerStats(_ args: Arguments, _ context: CallContext) throws -> JSON {
        guard let engine = context.read.engine else {
            throw ToolError("Player stats come from FM's own rules, which are off on this build of FM, so there are none rather than guesses.")
        }
        let competition = try args.choice("competition", Self.statCompetitions.map(\.name)) ?? "all"
        let scope = Self.statCompetitions.first { $0.name == competition }?.scope ?? RulesEngine.clubTotal
        let per90 = try args.bool("per_90") ?? true
        var stats = try Self.chosenStats(args)
        let order = try Self.statOrder(args)
        if case .stat(let stat) = order, !stats.contains(stat) { stats.append(stat) }
        let descending = try args.bool("descending") ?? (order != .name)
        let minutesMin = try args.int("minutes_min", in: 0...100_000) ?? 0
        let limit = try args.int("limit", in: 1...100) ?? 25
        let wholeLeague = try args.bool("whole_league") ?? false

        let (club, catalogue) = try clubName(try args.string("club"), context)
        let squads = catalogue.squads(for: club).filter { $0 != OpenSquad.allSquads }
        let known = wholeLeague ? Names.squadOrder : squads
        let wanted = try args.string("squad") ?? (wholeLeague || squads.contains("First team") ? "First team" : "all")
        var shown: String?
        if wanted.caseInsensitiveCompare("all") != .orderedSame {
            guard let match = known.first(where: { $0.caseInsensitiveCompare(wanted) == .orderedSame }) else {
                throw ToolError((wholeLeague ? "No squad is called \(wanted)." : "\(club) has no squad called \(wanted).")
                                + " Squads: \(known.joined(separator: ", ")), or all.")
            }
            shown = match
        }

        var pairs: [(String, JSON)] = []
        var clubs: Set<String> = [club]
        if wholeLeague {
            let league = try Self.league(of: club, context.db)
            clubs = league.clubs
            pairs.append(("league", .string(league.name)))
            pairs.append(("clubs", .int(clubs.count)))
            if let side = league.side { pairs.append(("side", .string(side))) }
        } else {
            pairs.append(("club", .string(club)))
        }
        // FM's stats are for the club a player plays for now, his loan club while on loan, so that's the club he's listed
        // under, in his squad there. On loan lists the club's own players out on loan instead.
        let players = context.db.players.filter { player in
            let onLoan = !player.loanClubFull.isEmpty
            if shown == "On loan" { return onLoan && clubs.contains(player.clubFull) }
            guard clubs.contains(onLoan ? player.loanClubFull : player.clubFull) else { return false }
            guard let shown else { return true }
            return (onLoan && !player.loanSquad.isEmpty ? player.loanSquad : player.squad) == shown
        }.stableSorted(by: Self.positionOrder)
        if wholeLeague, players.count > Self.rankingCap {
            throw ToolError("That's \(players.count) players, and a league's ranking asks FM about \(Self.rankingCap) at most so it stays "
                            + "quick. Choose one squad, such as First team.")
        }

        // By the player himself, as a uid can come twice in a read.
        let lines = Dictionary(players.map { (ObjectIdentifier($0), engine.playerStats(player: $0, season: scope, stats: stats)) },
                               uniquingKeysWith: { first, _ in first })
        func value(_ player: Player) -> Double? {
            guard case .stat(let stat) = order else { return nil }
            guard let line = lines[ObjectIdentifier(player)] ?? nil else { return nil }
            return per90 && !stat.isPercentage ? line.per90[stat] : line.totals[stat]
        }
        let kept = players.filter { player in (lines[ObjectIdentifier(player)] ?? nil).map { $0.minutes >= minutesMin } ?? true }
        let ordered: [Player]
        switch order {
        case .name:
            ordered = kept.stableSorted { a, b in descending ? a.name > b.name : a.name < b.name }
        case .minutes, .stat:
            // Rows with no value go last either way.
            ordered = kept.stableSorted { a, b in
                let x = order == .minutes ? (lines[ObjectIdentifier(a)] ?? nil).map { Double($0.minutes) } : value(a)
                let y = order == .minutes ? (lines[ObjectIdentifier(b)] ?? nil).map { Double($0.minutes) } : value(b)
                guard let x else { return false }
                guard let y else { return true }
                return descending ? x > y : x < y
            }
        }

        let failed = kept.filter { (lines[ObjectIdentifier($0)] ?? nil) == nil }.count
        pairs += [("squad", .string(shown ?? "all")), ("competition", .string(competition)),
                  ("figures", .string(per90 ? "per 90 minutes" : "totals")), ("players", .int(kept.count)),
                  ("shown", .int(min(limit, kept.count))), ("order", .string(order.name + (descending ? ", highest first" : ", lowest first")))]
        if failed > 0 {
            pairs.append(("not_available", .string("FM's stats didn't answer for \(failed) of these players, whose rows say not available.")))
        }
        pairs.append(("note", .string(Self.playerStatsNote)))

        var fields = Output.columns(["Name", "Position"], in: Columns.forPlayers(), context.visibility)
        if wholeLeague || shown == "On loan" {
            fields.append(Output.Field(name: "Club") { person in
                guard let player = person as? Player else { return nil }
                return .string(player.loanClubFull.isEmpty ? player.clubFull : player.loanClubFull)
            })
        }
        fields.append(Output.Field(name: "Minutes") { person in
            guard let player = person as? Player else { return nil }
            guard let line = lines[ObjectIdentifier(player)] ?? nil else { return .string(Self.notAvailable) }
            return .int(line.minutes)
        })
        for stat in stats {
            let name = per90 && !stat.isPercentage ? stat.name + " per 90" : stat.name
            fields.append(Output.Field(name: name) { person in
                guard let player = person as? Player else { return nil }
                guard let line = lines[ObjectIdentifier(player)] ?? nil else { return .string(Self.notAvailable) }
                return (per90 && !stat.isPercentage ? line.per90[stat] : line.totals[stat]).map(Self.statNumber)
            })
        }
        return .object(pairs + Output.rows(Array(ordered.prefix(limit)), fields))
    }

    /// The stats asked for, in the order asked, or all of them.
    static func chosenStats(_ args: Arguments) throws -> [PlayerStat] {
        guard let items = try args.array("stats"), !items.isEmpty else { return PlayerStat.allCases }
        var stats: [PlayerStat] = []
        for item in items {
            guard let typed = item.string, let stat = statNamed(typed) else {
                throw ToolError("\(item.string ?? item.text) isn't one of the stats FM Starship has checked: "
                                + PlayerStat.allCases.map(\.name).joined(separator: ", ") + ".")
            }
            if !stats.contains(stat) { stats.append(stat) }
        }
        return stats
    }

    /// A stat by its name, or by its column's name with " per 90", ignoring case.
    static func statNamed(_ typed: String) -> PlayerStat? {
        var name = typed.trimmingCharacters(in: .whitespaces)
        if name.lowercased().hasSuffix(" per 90") { name = String(name.dropLast(" per 90".count)) }
        return PlayerStat.allCases.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }
    }

    enum StatOrder: Equatable {
        case minutes, name, stat(PlayerStat)

        var name: String {
            switch self {
            case .minutes: return "Minutes"
            case .name: return "Name"
            case .stat(let stat): return stat.name
            }
        }
    }

    static func statOrder(_ args: Arguments) throws -> StatOrder {
        guard let typed = try args.string("sort") else { return .minutes }
        if typed.caseInsensitiveCompare("Minutes") == .orderedSame { return .minutes }
        if typed.caseInsensitiveCompare("Name") == .orderedSame { return .name }
        guard let stat = statNamed(typed) else {
            throw ToolError("sort must be Minutes, Name or one of the stats: " + PlayerStat.allCases.map(\.name).joined(separator: ", ") + ".")
        }
        return .stat(stat)
    }

    /// A club's league, as its first team's players have it, and the clubs in it from the same nation and side of FM's men's
    /// and women's football, as countries can share a league's name and a women's league can have a men's.
    static func league(of club: String, _ db: Database) throws -> (name: String, clubs: Set<String>, side: String?) {
        let first = db.players.filter { $0.clubFull == club && $0.loanClub.isEmpty && $0.squad == "First team" }
        guard let one = first.first(where: { !$0.league.isEmpty }) else {
            throw ToolError("FM Starship doesn't know \(club)'s league, so it can't rank one.")
        }
        var side: String?
        let clubs = Set(db.players.filter { player in
            guard player.squad == "First team", player.loanClub.isEmpty, player.league == one.league,
                  player.clubNation == one.clubNation else { return false }
            return !db.knowsSides || player.isWoman == one.isWoman
        }.map(\.clubFull))
        if !db.knowsSides { side = "Men's and women's football together: FM Starship couldn't tell them apart on this build of FM." }
        return (one.league, clubs, side)
    }

    /// A stat for an answer: whole when it is, else to two decimals.
    static func statNumber(_ value: Double) -> JSON {
        guard value.isFinite else { return .null }
        let rounded = (value * 100).rounded() / 100
        if let whole = Int(exactly: rounded) { return .int(whole) }
        return .double(rounded)
    }

    /// For `person`: his stats in all competitions together and in each he's played in, in total and per 90, and "not
    /// available" where FM's stats didn't answer. None when FM's rules are off, or he hasn't played.
    static func performanceStats(_ player: Player, _ engine: GameRulesEngine?) -> JSON? {
        guard let engine else { return nil }
        let names = ["all": "All competitions", "league": "League", "cup": "Cup", "continental": "Continental"]
        let split: [(String, JSON)] = statCompetitions.compactMap { competition, scope in
            let name = names[competition] ?? competition
            guard let line = engine.playerStats(player: player, season: scope, stats: PlayerStat.allCases) else {
                return (name, .string(notAvailable))
            }
            guard line.minutes > 0 else { return nil }
            let totals = PlayerStat.allCases.compactMap { stat in line.totals[stat].map { (stat.name, statNumber($0)) } }
            let per90 = PlayerStat.allCases.compactMap { stat in line.per90[stat].map { (stat.name, statNumber($0)) } }
            return (name, .object([("Minutes", .int(line.minutes)), ("Totals", .object(totals)), ("Per 90", .object(per90))]))
        }
        return split.isEmpty ? nil : .object(split)
    }
}
