# Changelog

What's new in each version of FM Starship. Versions up to 27.0.5 are on the
[Releases](https://github.com/FMStarship/FMStarship/releases) page.

## 27.0.11

- **Works with FM's 27.2.1 update (27.2.1.2536568, 15 December).** FM's rules (role stars, "would join you" and the other
  answers FM gives) and ban counts are back on, in the app and for your AI agent, and FM Starship's tab inside FM comes back.
  The tab has been checked on this build and is listed for it.
- **Staff attributes follow FM's own setting for them.** With FM showing words (its default), FM Starship shows FM's own words, in
  the game's language, and with FM showing numbers, it shows numbers. Help > Compatibility says which. Lists and rankings still go
  by the numbers underneath.
- **New for your AI agent: players' performance stats.** Through FM Starship's MCP server, your agent can now see each player's
  passes, headers, tackles, interceptions, dribbles, shots, distance covered, possession won and lost, expected assists,
  clearances, blocks and fouls this season. It gets them per 90 minutes or in total, in all competitions or each apart, and can
  rank them across your squad or your whole league. They're FM's own figures from its player stats.
- **Your AI agent sees staff nationality.** The MCP server's club staff list and recommended staff now give each person's nation,
  and recommended staff can be narrowed to one nation, for challenges such as a Spanish-only Barcelona.
- **Fixed: your AI agent sees both sides' xG and shots in your results again.** A goalkeeper's xG faced was being counted as his
  own, so FM Starship's check of the team stats failed and left them out.
- **Fixed: "Self-checks failed (duplicate staff)" on a new save.** FM gives a few people no ID at first, and FM Starship took them
  for duplicates. Each now opens as themselves, in profiles and Compare and inside FM. Until FM gives them an ID, they can't go on
  a shortlist, and FM Starship says so.
- **Fixed: the Dashboard's wage room was empty for a club over its wage budget.** It now shows how far over, in red, and the
  Squad and Staff overviews and your AI agent say the wages are that much over budget.
- **Fixed: the Squad overview and the Best eleven asked for the live game while FM was running.** When a read of your save doesn't
  find your tactic, they and the Dashboard's Your team now say so. Load Save reads it again. The overviews no longer show the
  previous save's results after a new read.

## 27.0.10

- **Works with FM's 27.2.0 update (27.2.0.2531741, 9 December).** FM's rules (role stars, "would join you" and the other
  answers FM gives) and ban counts are back on, in the app and for your AI agent, and FM Starship's tab inside FM comes back.
  The tab has been checked on this build and is listed for it, and its tables fill again with FM's new way of setting a
  table's columns.

## 27.0.9

- **Works with FM's 27.1.1 update (27.1.1.2511875, 25 November).** FM's rules (role stars, "would join you" and the other
  answers FM gives) are back on, and FM Starship's tab inside FM comes back. The tab has been checked on this build, and is listed
  for it.
- **New: your AI agent can read your save.** FM Starship now comes with a local, read-only MCP server and a skill for AI agents
  such as Hermes Agent, Claude Desktop and Claude Code. It follows Hidden attributes, and the README explains how to connect one.
  Through it, an agent can follow your matches and your players' fitness: your fixtures, results and league table, each
  player's rating, goals, assists, cards and xG in a recent match, condition, match sharpness, morale, happiness with his
  playing time, bans, yellow cards toward a ban and home-grown status, his season split by competition, his match load over the
  last 14 days, the team you've picked for the next match with warnings for anyone banned or injured, your scout's predicted
  line-up for the opponent, recommended staff, and how your players have developed since FM Starship first recorded them. It
  also sees what came into your FM inbox in about the last month, who and what each item is about; your squad counted against
  each competition's registration rules, also as if a player joined or left; each played match's team stats and xG for both
  sides; the Champions League's league-phase table; and goals clauses with the goals so far. It can leave friendlies out, and a
  postponed match is listed once, on its new date.
- **Recommended staff shows whether each person would take the job you're filling (Takes job),** from Football Manager's own
  answer, and "Only staff who'd join" now leaves out people who'd join only in a bigger job, such as a director of football
  offered recruitment analyst. Would join names the team Football Manager was asked about, such as "First team, U19", and for a
  second team such as Molde 2, Recommended staff goes by whether they'd take the job there. The Staff search's "Interested in
  joining you" filter is named after those teams too.
- **FM Starship tells you when your save has moved on since it was read,** reads it again when you open its window, and says
  plainly when a list couldn't be narrowed to people who'd join.
- **With the app and FM open together, Hidden attributes and Ability follow each other within two seconds,** and changing a
  setting in one no longer puts back settings you'd since changed in the other.
- **The Players search starts on your club's side of men's and women's football,** so a men's club's search shows men's players
  and a women's club's women's. Choose Any under Men or women in the filters to see both.
- **Take people off a shortlist, and delete shortlists.** On the Shortlists screen, right-click people in an open shortlist and
  choose Remove … from "<shortlist>", or right-click a shortlist and choose Move to Trash. The previous version is kept as a
  backup, as when you add people. A change made to a shortlist inside FM reaches FM Starship once you save that shortlist again
  from FM, because FM Starship shows FM's shortlist files.
- **Staff Adaptability shows with the other staff attributes,** as in FM: on the profile, as a column and a filter rule, in exports
  and in Compare, with Hidden attributes on or off. A player's Adaptability stays hidden.
- **Add a rule in the search filters.** The Attributes tab of the player and staff searches has an Add a rule button, so you can
  filter on up to 20 attributes instead of 8.
- **Inside FM, FM Starship no longer looks for shortlists outside FM's own folder**, such as Documents or iCloud Drive, where
  macOS could ask whether FM may.
- **Inside FM, cancelling the filter window no longer brings back filters on hidden attributes** after Hidden attributes was
  switched off in FM Starship's tab.
- **FM Starship no longer risks closing FM when FM's memory holds a leftover or freed record,** as it could on some saves when
  you pressed Load Save inside FM.
- **About 2,000 players FM Starship was missing are found,** most of them over 30, Harry Kane among them. FM keeps them as a
  player and a member of staff at once, and the few who really are player-coaches show as staff too.
- **The "self-checks failed: duplicate players" warning no longer appears for leftover copies FM keeps in memory,** and they no
  longer show up in searches.
- **Recommended staff compares against your staff at the team you're recruiting for,** not everyone with that job at the club.
- **A player's profile shows his cup and continental matches under the right names,** and no longer shows an international count
  that didn't match FM's.
- **Growth room shows only for players young enough to still grow,** up to 23, and up to 27 for goalkeepers, and sorting by it
  puts the most room first.

## 27.0.8

- **Works with FM's 27.1.0 update (27.1.0.2505117, 17 November).** FM's rules (role stars, "would join you" and the other answers
  FM gives) are back on, the Squad planner reads your tactic from FM's tactics screen again, and FM Starship's tab inside FM comes
  back. FM 27.1.0 changed how its tables hold their rows and their column settings, and FM Starship reads both again, so its
  values show in FM's tables, at their own width. The tab has been checked on this build, and is listed for it.

## 27.0.7

- **Works with FM's update of 12 November (27.0.1.2503222).** FM's rules (role stars, "would join you" and the other answers
  FM gives) are back on, after 27.0.6 switched them off for an FM build it didn't know. FM Starship's tab inside FM has been
  checked on it, and is listed for it.
- **Add FM Starship to FM from the app, without Xcode.** FM Starship > Add FM Starship to FM… copies the plugin and its launcher
  into place and shows the Steam launch option to set, with a Copy button and the steps. If you added a build you made yourself, it
  asks before replacing it. The app carries both, notarized with it, and refreshes the plugin it installed when it updates.
  FM Starship > Remove FM Starship from FM… takes it away again.
- **A safety net for FM Starship inside FM.** If FM closes twice in a row before FM Starship's tab has settled in, FM starts
  without it until the next FM Starship update, and the app tells you why.
- **FM Starship's tab stays out of a version of FM it hasn't been checked on,** and the app tells you once that it comes back
  with the next FM Starship update. FM itself starts as normal.
- **Remove keeps the launcher.** Removing FM Starship from FM takes away the plugin and FM's table files but leaves the launcher, so
  Steam still starts FM if the launch option is still set. FM then starts without the FM STARSHIP tab. Clearing the launch option is
  still recommended, and Add puts everything back.
- **Position columns sort in FM's order.** Clicking a Position column now goes goalkeeper first, then each line from right to left
  (DR, WBR, DC, DL, WBL), then DM, midfield, attacking midfield and strikers, as FM's own lists do. Columns of a player's positions
  go by the position they're rated best at; columns of places in a tactic go by the place, so DC (R) comes before DC (L).
- **Ability inside FM.** The FM STARSHIP tab has an Ability dropdown beside its Hidden attributes switch, for showing CA and PA
  exactly, as stars, or not at all. It sets the same setting as the app's toolbar, and every screen is drawn again when it changes.
  While Hidden attributes is off, it says Off and can't be changed, as in the app.
- **Both settings moved to each screen's title row** inside FM, at its right. In the row of screen names they squeezed the names
  until they wrapped.
- **A menu on the FM STARSHIP tab.** Like FM's own tabs, it has an arrow beside its name. Hovering it opens a menu of its seven
  screens, from any of FM's screens, and FM dims the rest of its screen as it does for its own menus. Choosing one opens the tab on
  that screen. Like FM's, the menu goes as soon as the pointer leaves the arrow and the menu.
- **Role, not Stars.** In the Squad planner's first team, Best eleven and Optimized tactic and roles, the column of FM's stars for
  each player in the role at their place is now called Role, in the app and inside FM. Inside FM, in Stars mode, CA and PA are
  called Ability and Potential, as FM's own star columns are, so the two kinds of stars no longer look like the same column twice.
- **FM's own stars inside FM.** In Stars mode, Ability, Potential and Role are drawn as FM's yellow stars, with room for all five,
  and they sort by stars. They're FM Starship's values, on its own scale, where CA 200 is five stars.

## 27.0.6

- **Works with FM27's full release.** FM's launch update (27.0.1.2494769) moved the game functions FM Starship runs for "would
  join", role stars, season stats, staff numbers, injury days and formation names. They're found again on the new build, and
  checked in FM with a live save.
- **FM Starship inside FM, as a preview.** A plugin adds an FM STARSHIP tab to FM27's top bar, with the Dashboard, Recommended
  signings, Bargains, the Squad planner, Shortlists, Players and Staff. Its screens are made of FM's own interface elements, and its
  lists are FM's own player and staff tables: names open FM's profiles, every column sorts, and FM's right-click menu works on the
  rows, acting in the game as it does in FM's lists. Recommended signings and Bargains have an Edit Search like FM's. The plugin
  never writes your save. It isn't in the disk image yet, so build it from the source with `Scripts/install-plugin.sh` and set the
  Steam launch option it prints, as the README explains. It has been tried on FM 27.0.1.2494769, the full release.
- **Reading FM is much quicker.** The agent now sends FM's memory in larger pieces. FM's own rules run faster in the interpreter,
  and FM is asked whether a player would join once per read rather than once per screen. On a 34,000-player save, a full read
  with season stats now takes about 5 seconds. You get the agent's part after updating and starting FM from FM Starship again.
- **Less work while FM runs.** FM Starship no longer looks through every process on the Mac every two seconds to find FM, and
  inside FM it doesn't look at all. Search lists are built in the background after a read.
- **Inside FM, the preview plugin is steadier:**
  - **On an FM build it hasn't been checked on,** it turns off what doesn't fit and says so, rather than crash or leave FM's
    screen blank.
  - **If the plugin is missing,** FM still starts from Steam, and `Scripts/install-plugin.sh --uninstall` removes it.
  - **After Load Save, a new day or a match,** the FM STARSHIP tab reads your save again, so it never shows another save's players
    or old figures.
  - **When FM quits,** the plugin stops cleanly.
  - **It does less on FM's main thread.**
- **A Hidden attributes switch inside FM.** The FM STARSHIP tab has its own Hidden attributes switch. Switching it, or the app's
  eye, redraws every screen at once, so no CA, PA or other hidden value is left showing.
- **Lists say why they're empty.** A list with nobody in it now says why: for example, that young signings are picked on PA,
  which is off.
- **Read timings in the log.** The app writes how long each part of a read takes to `~/Library/Logs/FM Starship/app.log`, to help
  find what makes a read slow.
- **Doubtful and Persuadable players count as willing to join.** "Would join" used to mean only players FM calls Interested. It
  now also takes in FM's Persuadable and Doubtful players, the levels FM's own recruitment search offers. Recommended signings,
  Bargains, Squad overview, the Squad planner and the "Would join you" filter all find more players, though the less keen may want
  a higher wage. A player's profile shows FM's word for how keen they are, for a transfer and for a loan.
- **Players at clubs without a manager.** FM Starship couldn't work out whether players at clubs with no manager would join, so it
  left them out of every "would join" list. On a test save that was about 1,500 players. It now gets FM's answer for them.
- **Free agents FM no longer has.** FM can keep an old copy of some players in memory. A free agent who only existed there could
  show in the Players list as someone you could sign, and checking whether he'd join never finished. Those players are now left out.
- **The transfer budget is what's left to spend.** FM Starship read the budget as the board last set it, not what FM shows as
  Available after the season's signings and sales. On a test save it showed Kr 30.12M where FM had Kr 9.01M left, so the Squad
  planner and Squad overview could pick signings you couldn't pay for. The Dashboard, Squad overview, the Squad planner and
  Bargains' max fee now use FM's figure.
- **Money is cut off, not rounded.** FM cuts figures in millions off, so a budget FM shows as Kr 9.01M read Kr 9.02M here. Money
  is now cut off the same way, and Bargains' max fee and the staff wage box no longer start above what you have.
