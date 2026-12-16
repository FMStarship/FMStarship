import Foundation
import StarshipCore
import StarshipSearch

/// One argument a tool takes, for its JSON Schema.
struct Parameter {
    let name: String
    let type: String
    let description: String
    var choices: [String]? = nil
    var items: JSON? = nil
    var required = false

    var schema: JSON {
        var pairs: [(String, JSON)] = [("type", .string(type)), ("description", .string(description))]
        if let choices { pairs.append(("enum", .array(choices.map { .string($0) }))) }
        if let items { pairs.append(("items", items)) }
        return .object(pairs)
    }
}

struct Tool {
    let name: String
    let title: String
    let description: String
    let parameters: [Parameter]
    let run: (Toolbox) -> (Arguments, CallContext) throws -> JSON

    var definition: JSON {
        let required = parameters.filter(\.required).map { JSON.string($0.name) }
        var schema: [(String, JSON)] = [("type", "object"), ("properties", .object(parameters.map { ($0.name, $0.schema) }))]
        if !required.isEmpty { schema.append(("required", .array(required))) }
        schema.append(("additionalProperties", false))
        return ["name": .string(name), "title": .string(title), "description": .string(description),
                "inputSchema": .object(schema),
                "annotations": ["title": .string(title), "readOnlyHint": true, "destructiveHint": false, "idempotentHint": true,
                                "openWorldHint": false]]
    }
}

extension Toolbox {
    private static let club = Parameter(name: "club", type: "string",
                                        description: "A club run by a human manager. Leave out for the user's own club.")
    private static let ownOrAnyClub = Parameter(name: "club", type: "string",
                                                description: "Any club's full name, as FM shows it in the game's language. Leave out for the user's own club.")
    private static let names = "Names of people, clubs, nations, leagues and personalities are as FM shows them, in the game's language. "
    private static let nationText = "The person's nationality, the first one FM lists, as FM names the nation in the game's language: Norge, not Norway, in a "
        + "Norwegian game. Matches any nation whose name contains the text, ignoring case. Start with = for the exact name: =Norge."
    private static let leagueText = "Part of a league's name as FM shows it in the game's language, ignoring case, or =Name for exactly. "
        + "Countries can share a league name, so check the Club nation column."
    private static let clubText = "Part of a club's name as FM shows it, ignoring case, or =Name for exactly. Matches where the person "
        + "plays and, for players, the club they're on loan at."
    private static let matchClub = Parameter(name: "club", type: "string",
                                             description: "The user's club if left out. Or a club in the user's league, or one the user's "
                                                + "club plays, by its full name as FM shows it.")
    private static let matchNames = "Competitions, stages and clubs are named as FM names them, in the game's language. "
    private static let competitiveText = "True leaves friendlies out (pre-season and other club friendlies, testimonials, "
        + "international friendlies), by FM's own type of competition, not its name. Everything if left out. A match whose "
        + "competition's type FM Starship couldn't read is kept, and a note says so."
    private static let limit = Parameter(name: "limit", type: "integer", description: "How many rows, 1-100. 25 if left out.")
    private static let sort = Parameter(name: "sort", type: "string",
                                        description: "A column to order by, by its name as in person, such as \"Value\", \"Age\", \"Finishing\" "
                                            + "or \"Starts\". \"Appearances\" orders by starts and sub appearances together.")
    private static let descending = Parameter(name: "descending", type: "boolean",
                                              description: "Highest first. Numbers default to highest first, text to A-Z.")
    private static let position = Parameter(name: "position", type: "string", description: "One of FM's positions.",
                                            choices: Names.positions)
    private static let rules = Parameter(name: "rules", type: "array",
                                         description: "Up to 20 attribute rules, FM's 1-20, by FM's attribute names.",
                                         items: ["type": "object", "properties": [
                                             "attribute": ["type": "string"], "at_least": ["type": "integer"], "at_most": ["type": "integer"],
                                         ], "required": ["attribute"]])

    static let tools: [Tool] = [
        Tool(name: "game_status", title: "Game status",
             description: "Whether FM is running with FM Starship, the game date, the clubs human managers run with their budgets, "
                + "which club the other tools use and its next fixture, whether Hidden attributes and Ability are on, whether "
                + "condition, sharpness, morale, playing time, suspensions, bookings toward a ban, home-grown status and squad rules can be read, whether staff attributes are FM's words or numbers, as FM is set to "
                + "show them, the units money is in, and how old the read is. Call first. refresh reads the save again.",
             parameters: [Parameter(name: "refresh", type: "boolean", description: "Read the save again now.")],
             run: { _ in { _, _ in [:] } }),
        Tool(name: "squad", title: "Squad",
             description: "One squad of a club, one compact row per player with uid: first team, reserves or B team, a youth team, "
                + "those out on loan, or all. Says which squads the club has. The season columns are the club total; League stats, "
                + "Cup stats and Continental stats give each competition's apps, minutes, goals, assists and average rating apart "
                + "(empty: none; \"not available\": FM's stats didn't answer); League stats starts with the league they're in, which "
                + "for a reserve or B-team player is the reserve league; Cup and Continental stats aren't named, since FM's split "
                + "doesn't say which competition (person's Recent matches does). Last match is each "
                + "player's latest match in FM's record of his form, with its competition and opponent and his minutes and rating "
                + "(both empty if he didn't play, and Last match didn't play then says why: unused substitute, not in the matchday "
                + "squad, suspended, injured, or reason not known), which shows rotation. Match load (14 days) is FM's: the matches he "
                + "played in the last 14 days and his minutes, out of 90 a match. "
                + "Condition and Sharpness are percentages, Morale 1-20, Playing time his happiness with it from -100 to 100, "
                + "Suspended the matches he's banned for in each competition, Bookings FM's own count of his yellow cards toward a "
                + "ban in each of his team's competitions with how many more bring one and its length (yellow cards only: a red-card ban "
                + "is in Suspended), and Home-grown club, nation or no.",
             parameters: [ownOrAnyClub,
                          Parameter(name: "squad", type: "string",
                                    description: "\"First team\", \"Reserves\", \"U21\", \"U19\", \"On loan\", ... or \"all\". First team if left out.")],
             run: { $0.squad }),
        Tool(name: "player_stats", title: "Player stats",
             description: "Players' performance stats this season from FM's own player stats, one compact row per player with uid, "
                + "name, position and minutes: headers, passes, progressive and key passes, clear cut chances created, tackles, "
                + "interceptions, dribbles, shots, distance covered, possession lost and won, expected assists, clearances, blocks "
                + "and fouls. Per 90 minutes or totals, in all competitions together or in the league, cup or continental "
                + "competitions apart, for one squad of a club or every club in that club's league. sort is the ranking. The "
                + "answer's note says what per 90 means and what's left out.",
             parameters: [ownOrAnyClub,
                          Parameter(name: "squad", type: "string",
                                    description: "\"First team\", \"Reserves\", \"U19\", \"On loan\", ... or \"all\". First team if left out."),
                          Parameter(name: "whole_league", type: "boolean",
                                    description: "Every club whose first team plays in the club's league, instead of the club alone, so the "
                                        + "ranking is the league's. At most \(Toolbox.rankingCap) players."),
                          Parameter(name: "competition", type: "string",
                                    description: "all (FM's club total) if left out.", choices: Toolbox.statCompetitions.map(\.name)),
                          Parameter(name: "per_90", type: "boolean", description: "Per 90 minutes, or false for totals. true if left out."),
                          Parameter(name: "stats", type: "array",
                                    description: "The stats to give, by these names. All of them if left out.",
                                    items: ["type": "string", "enum": .array(PlayerStat.allCases.map { .string($0.name) })]),
                          Parameter(name: "minutes_min", type: "integer", description: "Only players with at least these minutes in the competition."),
                          Parameter(name: "sort", type: "string",
                                    description: "Minutes, Name or a stat's name; the figure shown, per 90 or total. Minutes if left out."),
                          descending, limit],
             run: { $0.playerStats }),
        Tool(name: "staff", title: "Staff",
             description: "A club's staff, one compact row each with uid, job, nationality and their best coaching areas. For a club no human "
                + "runs whose read has no coaching or medical staff, a note says the rest of its staff isn't known.",
             parameters: [ownOrAnyClub],
             run: { $0.staff }),
        Tool(name: "person", title: "Person",
             description: "One player or member of staff in full, by uid: attributes, positions, roles, season stats in total and "
                + "by competition (league, cup, continental), his performance stats in total and per 90 in all competitions and "
                + "each he's played in (as player_stats, whose note explains them), form, his recent matches (friendlies too, unless competitive is set) with competition, opponent, minutes, rating, "
                + "goals and assists, or why he didn't play (unused substitute, not in the matchday squad, suspended, injured), his match load over the last 14 days, injury, condition, sharpness, morale, playing time, each suspension, his yellow cards toward a ban under each rule set, home-grown status, contract, "
                + "wage, value, release clauses, his clauses for goals in the season with his league goals this season and whether "
                + "they've reached each, personality and media handling, and whether they'd join the user's club.",
             parameters: [Parameter(name: "uid", type: "integer", description: "From any list's uid column.", required: true),
                          Parameter(name: "matches", type: "integer", description: "How many recent matches, 0 to 40. 10 if left out."),
                          Parameter(name: "competitive", type: "boolean",
                                    description: competitiveText),
                          Parameter(name: "kind", type: "string",
                                    description: "For a uid that's a player and a member of staff, as a player/manager is: which side. The player if left out.",
                                    choices: ["player", "staff"])],
             run: { $0.person }),
        Tool(name: "search_players", title: "Search players",
             description: Toolbox.names + "Players anywhere in the save, filtered as in FM Starship's player search. Money is in the user's "
                + "currency as full amounts, wages per the user's wage period (see game_status). Gives the number found and the top rows.",
             parameters: [
                Parameter(name: "name", type: "string", description: "Part of a name."),
                position,
                Parameter(name: "min_rating", type: "integer", description: "Rating at the position at least, 1-20. 15 if left out."),
                Parameter(name: "age_min", type: "integer", description: "Age at least."),
                Parameter(name: "age_max", type: "integer", description: "Age at most."),
                Parameter(name: "nation", type: "string", description: Toolbox.nationText),
                Parameter(name: "league", type: "string", description: Toolbox.leagueText),
                Parameter(name: "club", type: "string", description: Toolbox.clubText),
                Parameter(name: "squad", type: "string", description: "Only this squad.", choices: Names.squadOrder + ["On loan"]),
                Parameter(name: "value_max", type: "number", description: "Value at most."),
                Parameter(name: "wage_max", type: "number", description: "Wage at most."),
                Parameter(name: "clause_max", type: "number",
                          description: "Has a release clause the user's club could pay, at most this amount."),
                Parameter(name: "contract_ends_by", type: "integer", description: "Contract ends in this year or before."),
                Parameter(name: "transfer_listed", type: "boolean", description: "Only transfer-listed players."),
                Parameter(name: "loan_listed", type: "boolean", description: "Only loan-listed players."),
                Parameter(name: "has_clause", type: "boolean", description: "Only players with a release clause."),
                Parameter(name: "exclude_not_for_sale", type: "boolean", description: "Leave out players their club won't sell."),
                Parameter(name: "fit_only", type: "boolean", description: "Leave out injured players."),
                Parameter(name: "height_min", type: "integer", description: "Height at least, in cm."),
                Parameter(name: "height_max", type: "integer", description: "Height at most, in cm."),
                Parameter(name: "personality", type: "string", description: "FM's personality as the save names it, in the game's language."),
                Parameter(name: "trait", type: "string",
                          description: "A player trait (preferred move) by its English name, whatever the game's language. A wrong one is answered with the list."),
                Parameter(name: "role", type: "string",
                          description: "Suits this role, by its English name with (IP) or (OOP), whatever the game's language. A wrong one is answered with the list."),
                Parameter(name: "other_side", type: "boolean",
                          description: "Also players from the other side of FM's men's and women's football, such as women for a men's club, "
                            + "whom the user's club can't sign. Left out unless true."),
                Parameter(name: "ca_min", type: "integer", description: "CA at least. Only while Ability is on."),
                Parameter(name: "ca_max", type: "integer", description: "CA at most. Only while Ability is on."),
                Parameter(name: "pa_min", type: "integer", description: "PA at least. Only while Ability is on."),
                Parameter(name: "pa_max", type: "integer", description: "PA at most. Only while Ability is on."),
                Parameter(name: "apps_min", type: "integer", description: "This season's appearances for their club at least, starts and sub appearances together, league, cup and continental together."),
                Parameter(name: "minutes_min", type: "integer", description: "This season's minutes for their club at least, all competitions together."),
                Parameter(name: "goals_min", type: "integer", description: "This season's goals for their club at least, all competitions together."),
                Parameter(name: "assists_min", type: "integer", description: "This season's assists for their club at least, all competitions together."),
                Parameter(name: "rating_min", type: "number", description: "This season's average rating for their club at least, all competitions together."),
                rules, sort, descending, limit,
             ],
             run: { $0.searchPlayers }),
        Tool(name: "search_staff", title: "Search staff",
             description: Toolbox.names + "Staff anywhere in the save, filtered as in FM Starship's staff search. Ordered by world reputation, "
                + "or by coaching stars in rank_by.",
             parameters: [
                Parameter(name: "name", type: "string", description: "Part of a name."),
                Parameter(name: "job", type: "string", description: "A job as FM names it, or \"Coaching staff\". Any job if left out."),
                Parameter(name: "nation", type: "string", description: Toolbox.nationText),
                Parameter(name: "league", type: "string", description: Toolbox.leagueText),
                Parameter(name: "club", type: "string", description: Toolbox.clubText),
                Parameter(name: "age_min", type: "integer", description: "Age at least."),
                Parameter(name: "age_max", type: "integer", description: "Age at most."),
                Parameter(name: "rank_by", type: "string", description: "A coaching area to rank and show stars for.", choices: Names.areasLong),
                Parameter(name: "min_stars", type: "number", description: "Stars in rank_by at least, 0.5-5."),
                Parameter(name: "wage_max", type: "number", description: "Wage at most."),
                Parameter(name: "contract_ends_by", type: "integer", description: "Contract ends in this year or before."),
                Parameter(name: "personality", type: "string", description: "FM's personality as the save names it, in the game's language."),
                rules, sort, descending, limit,
             ],
             run: { $0.searchStaff }),
        Tool(name: "shortlists", title: "Shortlists",
             description: "The user's FM shortlists in FM's own folder, with how many people each holds.",
             parameters: [Parameter(name: "kind", type: "string", description: "Only player or staff shortlists.", choices: ["players", "staff"])],
             run: { _ in { _, _ in [:] } }),
        Tool(name: "shortlist", title: "Shortlist",
             description: "The people on one shortlist, as rows, in the shortlist's order. Says how many it holds.",
             parameters: [Parameter(name: "name", type: "string", description: "The shortlist's name.", required: true),
                          Parameter(name: "kind", type: "string", description: "Players or staff, if two share a name.", choices: ["players", "staff"]),
                          limit],
             run: { $0.shortlist }),
        Tool(name: "club_overview", title: "Club overview",
             description: "FM Starship's dashboard for the user's club: facts, budget, the players who need action now, and its best prospects.",
             parameters: [club],
             run: { $0.clubOverview }),
        Tool(name: "squad_overview", title: "Squad overview",
             description: "Each place in the user's tactic: who plays there, their role stars, how they stand against the league, cover and notes. Needs FM's rules on this build.",
             parameters: [club],
             run: { $0.squadOverview }),
        Tool(name: "selection", title: "Matchday squad",
             description: "The user's starting eleven and bench for the next match, as saved in FM's tactics now (the user may still "
                + "change them): each starter's position and role with and without the ball, the substitutes in FM's bench order, "
                + "each player's condition, sharpness, suspensions and injury, and warnings for a picked player who is banned for the "
                + "next match's competition or injured on its day. With the next match, and FM's scout's predicted line-up of the "
                + "opponent (eleven with roles, and substitutes) when FM has an opposition report on them; none when it hasn't.",
             parameters: [club],
             run: { $0.selection }),
        Tool(name: "inbox", title: "Inbox",
             description: "What happened at the user's club, from FM's inbox as FM keeps it now, newest first: each item's date, "
                + "kind (FM's own, in plain words, such as injury report, contract expires soon, transfer completed, board "
                + "confidence update), who sent it with their job, and the team it's for (first team, reserves, a youth team, or "
                + "not addressed to one team: FM's own news item copied in, such as a ban or a call-up for one of the club's "
                + "players). For injury reports, the player, FM's name for the injury and its length in days; for contracts "
                + "expiring soon, whose, with the contract FM has for them now; for a transfer completed, the person, the other "
                + "club and which way it went when FM's transfer timeline has it; for a come-and-get-me plea, the player and the club he wants; for a player unhappy with training, the "
                + "player; for a fine, the player (not the amount); for coach feedback on a player, the player (not what it says); "
                + "for a contract add-on activated, the player, and for the clause for goals in the season, how many and its sum; "
                + "for a transfer offer confirmed, the person, the other club, the fee and which way it goes when FM's transfer "
                + "timeline has it. FM's timeline keeps only the manager's notable moves, so most transfers have no direction. "
                + "Other kinds say nothing more, as FM keeps no text for an item. important keeps the kinds a manager acts on: "
                + "injuries, transfers, bids and offers, come-and-get-me pleas, unhappiness, fines, contracts and the board. FM "
                + "keeps only about the last month, and window says from when: anything older isn't there, which doesn't mean it "
                + "didn't happen. Read and unread aren't known. The kinds there are counted in kinds.",
             parameters: [club,
                          Parameter(name: "since", type: "string", description: "Only items on this date or later, YYYY-MM-DD."),
                          Parameter(name: "kind", type: "string",
                                    description: "Only items whose kind contains this, ignoring case, such as \"injury\" or \"contract\"."),
                          Parameter(name: "important", type: "boolean",
                                    description: "true: only injuries, transfers, bids and offers, come-and-get-me pleas, unhappiness, "
                                        + "fines, contracts and board items. false: only the rest (staff meeting advice, press, "
                                        + "odds, previews, coach feedback, bans and the like). Left out: all."),
                          Parameter(name: "limit", type: "integer", description: "How many items, 1-200. 50 if left out.")],
             run: { $0.inbox }),
        Tool(name: "squad_rules", title: "Squad rules",
             description: Toolbox.matchNames + "Each competition's squad rules as FM holds them, counted against the user's club "
                + "by FM's own per-player values. FM keeps no registration list for the club, so which players FM counts isn't "
                + "known: each rule is counted for the first team and for the whole club (everyone at the club now, not those "
                + "out on loan), and has a standing (within, at the limit, under the minimum by N, over the maximum by N) only "
                + "where the two agree, as in \"not home-grown: 9 of at most 9 (at the limit)\". Where they don't, it says "
                + "\"depends on which players FM counts: first team N, whole club M\" and gives no standing. players lists who "
                + "at the club counts toward each rule, with their squad. at_or_past_a_limit lists the rules the squad is on or "
                + "past both ways, and depends_on_which_players_fm_counts the rest that aren't settled. Without competition, the "
                + "club's league and the competitions in its fixtures from the last 120 days on, with no_squad_rules naming "
                + "those FM holds none for, such as a cup. It isn't a registration list: it doesn't settle who FM lets play in "
                + "a competition. Rules for a matchday squad, the team on the pitch, a season or wages are given with FM's "
                + "number but not counted. With add or remove, if_changed counts each rule again as if those players joined "
                + "the first team or left the club, by FM's own values and the same standing rule, as in \"not home-grown: 9 → 10 "
                + "of at most 9 (over the maximum by 1)\", with a list of the rules then at or past a limit; a rule FM can't "
                + "answer for a player at another club, such as a contract rule, is not_known. The first question takes a few seconds.",
             parameters: [club,
                          Parameter(name: "competition", type: "string",
                                    description: "One competition, by its name as FM shows it, ignoring case, or part of it. Any "
                                        + "competition FM holds fixtures of, such as one the club could qualify for."),
                          Parameter(name: "add", type: "array",
                                    description: "Players' uids to count as joining the first team: from another club or none, "
                                        + "back from a loan, or from another of the club's squads.",
                                    items: ["type": "integer"]),
                          Parameter(name: "remove", type: "array",
                                    description: "Players' uids at the club to count as leaving it.",
                                    items: ["type": "integer"])],
             run: { $0.squadRules }),
        Tool(name: "staff_overview", title: "Staff overview",
             description: "Each backroom job and training area at the user's club: who's in post, how they stand against the league, and empty places.",
             parameters: [club],
             run: { $0.staffOverview }),
        Tool(name: "fixtures", title: "Fixtures",
             description: Toolbox.matchNames + "A club's matches, oldest first, from today unless from or to is given, friendlies too unless competitive is set: date, kick-off, "
                + "competition, stage, league round, home or away (H/A), opponent, and for played matches the score (home team "
                + "first), the result for the club, the aggregate of a two-legged tie with the teams' names (\"Apoel Nikosia 2-4 Molde "
                + "FK\"), attendance, and the goals with their minutes and assists. Scores are checked against the league table; for a "
                + "club whose competition has no table FM Starship can read, such as a league FM runs in the background, they're "
                + "given with checked false and a note saying so; checked is true for a score that was checked. A match FM has moved "
                + "is listed once, on its date now; one whose current date FM Starship can't tell has no date, and the note gives the "
                + "dates FM holds for it. The first question about a club takes a few seconds.",
             parameters: [matchClub,
                          Parameter(name: "from", type: "string", description: "First date, YYYY-MM-DD. Today if neither from nor to is given."),
                          Parameter(name: "to", type: "string", description: "Last date, YYYY-MM-DD."),
                          Parameter(name: "competitive", type: "boolean",
                                    description: competitiveText),
                          limit],
             run: { $0.fixtures }),
        Tool(name: "results", title: "Results",
             description: Toolbox.matchNames + "A club's played matches, newest first, friendlies too unless competitive is set, with score, result, aggregate (with the teams' "
                + "names), attendance and goals, and for the user's club its xG and shots where known. With date, one match, with each "
                + "of the club's players who played: minutes, rating, goals, assists, cards and xG, and those who didn't with why "
                + "(unused substitute, not in the matchday squad, suspended, injured); and for the user's club, both sides' team stats "
                + "(possession, xG, shots, shots on target, fouls, goals) while FM still has the match's post-match news, about the last "
                + "few weeks. FM keeps only each player's last 20 matches for a team, so an older match can miss players. Scores are "
                + "checked against the league table; for a club whose competition has no table FM Starship can read, such as a league "
                + "FM runs in the background, they're given with checked false and a note saying so; checked is true for a score "
                + "that was checked.",
             parameters: [matchClub,
                          Parameter(name: "date", type: "string", description: "One match's date, YYYY-MM-DD, for its players."),
                          Parameter(name: "limit", type: "integer", description: "How many matches, 1-50. 10 if left out."),
                          Parameter(name: "competitive", type: "boolean",
                                    description: competitiveText)],
             run: { $0.results }),
        Tool(name: "league_table", title: "League table",
             description: Toolbox.matchNames + "The table of a club's league, as FM has it now: position, played, won, drawn, lost, "
                + "goals for and against, goal difference, points, and the home and away records. Leagues with several stages, "
                + "such as play-offs, a split or groups, aren't checked yet. It says when a club's competition has no table "
                + "FM Starship can read. With competition, the table of that competition's league stage the club is in, such as "
                + "the Champions League's league phase, given only when every club's row adds up to its results in the stage, "
                + "overall, home and away; otherwise it says why it isn't given. It adds the club's position and points, lines: "
                + "where FM's own places for the stage lead (through: straight on, promotion or the next round; play_off: a play-off "
                + "for it; relegation_play_off; relegated), each with the club and points on its place nearest the middle of the "
                + "table, where FM's settings give them; and still_to_play: the club's matches in the stage from today not played yet.",
             parameters: [Parameter(name: "club", type: "string",
                                    description: "The user's club if left out, for the user's league. Or a club in it, or one the user's club plays, for that club's league."),
                          Parameter(name: "competition", type: "string",
                                    description: "A competition the club's fixtures name, as fixtures gives it, in the game's language: "
                                        + "\"UEFA Champions League\" for its league phase. The club's league if left out. A name its "
                                        + "fixtures don't give is answered with the ones they do.")],
             run: { $0.leagueTable }),
        Tool(name: "compare", title: "Compare",
             description: "Two to four players, or two to four staff, side by side.",
             parameters: [Parameter(name: "uids", type: "array", description: "Two to four uids, all players or all staff.",
                                    items: ["type": "integer"], required: true), club,
                          Parameter(name: "kind", type: "string",
                                    description: "Players or staff, for a uid that's both, as a player/manager is. If left out, staff when every uid is one and not every uid is a player, else players.",
                                    choices: ["player", "staff"])],
             run: { $0.compare }),
        Tool(name: "development", title: "Development",
             description: "How a club's players have developed, from FM Starship's own record, not FM's: a snapshot of the squad on "
                + "each game day FM Starship read the save, in the app or in its tab inside FM, so a gap between dates is days nobody "
                + "read it. Compares two records, the newest (or the last up to until) and the oldest in the 90 days before it "
                + "unless since is given, as compared says: each player's CA and PA (while Ability is on) and every attribute that "
                + "went up or down, by how much, with those who joined or left in between listed apart. With uid, one player at "
                + "every recorded date from since to until, the whole record if neither is given: CA, PA and the attributes that "
                + "moved most, and every change over those dates.",
             parameters: [Parameter(name: "club", type: "string",
                                    description: "The user's club if left out. Or another club FM Starship has a record of, by its full name."),
                          Parameter(name: "since", type: "string",
                                    description: "Compare from the first record on or after this date, YYYY-MM-DD. If left out, the "
                                        + "oldest in the 90 days up to the newest compared, or the latest before them if none is; "
                                        + "with uid, the oldest."),
                          Parameter(name: "until", type: "string",
                                    description: "Compare to the last record on or before this date, YYYY-MM-DD. The newest if left out."),
                          Parameter(name: "squad", type: "string", description: "Only players in this squad now: \"First team\", \"U19\", \"On loan\", ... as squad names them."),
                          Parameter(name: "uid", type: "integer", description: "One player, at every recorded date from since to until.")],
             run: { $0.development }),
        Tool(name: "recommend_signings", title: "Recommended signings",
             description: "FM Starship's recommended signings for the user's club: the best players who'd join, from FM's own answer.",
             parameters: [
                Parameter(name: "mode", type: "string", description: "best if left out.", choices: ["best", "young", "budget"]),
                position,
                Parameter(name: "max_fee", type: "number", description: "Value at most, a full amount in the user's currency."),
                Parameter(name: "show", type: "string", description: "all if left out.", choices: ["all", "free_agents", "no_free_agents"]),
                Parameter(name: "include_loans", type: "boolean", description: "Players who'd come on loan too."),
                Parameter(name: "upgrades_only", type: "boolean", description: "Only players better than the club's best there. true if left out."),
                Parameter(name: "limit", type: "integer", description: "How many rows, 1-10. 10 if left out."),
                club,
             ],
             run: { $0.recommendSignings }),
        Tool(name: "recommend_staff", title: "Recommended staff",
             description: Toolbox.names + "FM Starship's recommended staff for the user's club, as its Recommended staff screen: the best "
                + "people for one backroom job, best first, and unless only_join is false only those FM says would join and would take "
                + "this job, from FM's own answers. Would join (as person's Would join your club) is FM's staff search answer about the "
                + "club and the team, for the job FM itself would weigh the person up for; Takes job is that same rule of FM's asked "
                + "about this job, so a director of football offered recruitment analyst, or a head physio offered physio, is No there. "
                + "Each row: age, job now, club, score for the job (stars for coaching "
                + "jobs), FM's stars, key attributes, wage, how much they want the job (FM's 1-20 and its word), the job they prefer, "
                + "would join (the teams FM said yes for, named as the teams FM asked about, such as \"First team, U19\", or No), takes "
                + "job (Yes or No), against the club's best in that job, and nationality. FM's staff search asks about a reserve team only when it "
                + "doesn't play in a senior league, and otherwise about a youth team: for a reserves job at a club whose second team "
                + "FM has no level for, such as Molde 2, the list goes by takes job, asked at that team itself, and interest says so. head "
                + "says who the club has and how many places the board allows; interest says what FM was asked, for whom it gave no "
                + "answer, and when it stopped at the best \(Toolbox.staffDeepest); wants_job_note, when there, says whose preference "
                + "Wants job is, for a job FM keeps no preference of its own for. Wages are in the user's "
                + "currency per the user's wage period (see game_status).",
             parameters: [
                Parameter(name: "role", type: "string", description: "The job, as the app names it.", choices: Toolbox.staffRoleNames,
                          required: true),
                Parameter(name: "level", type: "string",
                          description: "The team the job is at: first_team if left out, reserves (the club's second team, such as its "
                            + "reserves, B team, 2nd team or U21) or youth (such as its U19). Manager is only reserves or youth. "
                            + "Takes job is asked at that team; Would join is FM's answer for the team FM's own staff search finds "
                            + "at that level, which interest names when it's another team.",
                          choices: Toolbox.staffLevels),
                Parameter(name: "wage_max", type: "number",
                          description: "Wage at most, a full amount in the user's currency. The club's wage room if left out, as the app's screen starts."),
                Parameter(name: "age_max", type: "integer", description: "Age at most."),
                Parameter(name: "nation", type: "string",
                          description: Toolbox.nationText + " Only that nation's candidates are ranked and asked about."),
                Parameter(name: "wants_job", type: "string",
                          description: "How much they must want the job, as FM rates it: open_to_it (10+, if left out), keen (15+), "
                            + "favourite (20) or anyone. FM keeps no preference for recruitment analyst, head performance analyst or "
                            + "head of sports science, so for those it filters on how much they want to be a performance analyst, or a "
                            + "sports scientist; for head physio and chief scout, on FM's one preference for physio or scout work.",
                          choices: Toolbox.staffKeenness),
                Parameter(name: "only_join", type: "boolean",
                          description: "Only staff FM says would join the club at that level and would take this job, or, where FM's "
                            + "level is another team, would take this job there and join the first team. true if left out. "
                            + "With false, would join is still FM's answer for each one listed, and takes job for those who'd join."),
                Parameter(name: "limit", type: "integer", description: "How many rows, 1-25. 10 if left out."),
                club,
             ],
             run: { $0.recommendStaff }),
        Tool(name: "find_bargains", title: "Bargains",
             description: "FM Starship's bargain finder for the user's club: contracts ending, free agents, release clauses, the transfer list, or wonderkids.",
             parameters: [
                Parameter(name: "kind", type: "string", description: "contracts_ending if left out.",
                          choices: ["contracts_ending", "free_agents", "release_clauses", "transfer_listed", "wonderkids"]),
                position,
                Parameter(name: "min_ca", type: "integer", description: "CA at least. Only while Ability is on."),
                Parameter(name: "max_age", type: "integer", description: "Age at most."),
                Parameter(name: "max_fee", type: "number", description: "Fee at most, a full amount in the user's currency."),
                Parameter(name: "only_join", type: "boolean", description: "Only players who'd join. true if left out."),
                Parameter(name: "limit", type: "integer", description: "How many rows, 1-25. 25 if left out."),
                club,
             ],
             run: { $0.findBargains }),
    ]
}
