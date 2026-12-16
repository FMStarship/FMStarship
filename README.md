# FM Starship

[![CI](https://github.com/FMStarship/FMStarship/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/FMStarship/FMStarship/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/FMStarship/FMStarship)](https://github.com/FMStarship/FMStarship/releases/latest)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20Noncommercial-blue)](LICENSE.md)

A native Mac scouting and club-management companion for Football Manager 27. It reads your running save and shows everything
the game knows about every player and member of staff, using the game's own rules for things like who would join you. On top of
that it has a club dashboard, squad and staff overviews, a squad planner built on your own tactic, a best eleven, and tactic advice
fitted to your squad. As a preview, it can also run [inside FM](#inside-fm-preview), as an FM STARSHIP tab made of the game's own
interface elements and player tables.

![The club dashboard](Assets/Screenshots/01-dashboard.jpg)

## FM Starship gives you three choices

**[The app](#using-it)**
- A Mac app that reads your running save: every player and member of staff in the game, searchable.
- FM's own role stars and "would join you" answers, with squad and staff overviews, a squad planner, bargains and shortlists.
- Hidden attributes off hides what FM hides.

**[The plugin](#inside-fm-preview)** (preview)
- FM Starship inside FM, as its own tab in FM's navigation bar.
- Built from FM's own tables, so its numbers sit next to FM's and right-click works as in FM.
- Added from the app's menu, with one launch option to paste into Steam.

**[The MCP server](#connecting-an-ai-agent)**
- Your AI agent asks FM Starship about your save itself: your squads and staff, fixtures, league table, inbox, or anyone in the game.
- No more CSV exports or screenshots, because it keeps up as you play.
- It runs on your Mac and only reads, with Hermes Agent, Claude or any other MCP client.

## Origins and credit

FM Starship is an unofficial Mac port of [FM Moleman](https://sortitoutsi.net/content/78068/fm-moleman-27), the free Windows tool.
FM Moleman's author doesn't make or support this version, so please [report Mac problems here](https://github.com/FMStarship/FMStarship/issues),
not to them.

Credit: **[MCM Gaming (FM Moleman)](https://ko-fi.com/mcmgaming)**. Much of FM Starship still comes from FM Moleman: the features,
the way the reader finds things in FM's memory, and the search, recommendation and file code, which were translated to Swift from
the Windows app. The Mac-only parts are listed further down. If FM Starship is useful to you, you can support MCM Gaming on Ko-fi.

FM Starship's own work is the in-game plugin (whose lists use the same search and recommendation code), the agent loaded into FM,
the ARM64 interpreter and its sandbox, tactic reading, the best eleven and optimized tactic, development curves and odds, the club
dashboard, the squad and staff overviews, and the app's design. The idea of running FM's own rules in an emulator, and which rules
to run, come from FM Moleman, whose emulator runs x86-64.

## What you need

- A Mac with Apple Silicon, on macOS 14 or later
- The Steam version of Football Manager 27. Other stores aren't supported.
- FM27 build 27.2.1.2536568 (15 December's update) for everything to work. When SI patches the game, features that run FM's own
  code switch off until FM Starship catches up. They switch off rather than show wrong numbers, and Help > Compatibility shows
  what's working on your build.

## Using it

1. Download the disk image from [Releases](https://github.com/FMStarship/FMStarship/releases/latest), open it and drag FM Starship to
   Applications. To build it yourself, run `Scripts/build-app.sh`, then open `build/FM Starship.app`.
2. **Start Football Manager from FM Starship**, not from Steam. Press Start Football Manager. Steam stays connected.
3. Load your save in the game, then press **Load Save** in FM Starship.

The app opens on your club's dashboard: what needs a decision, who's coming through, and what the health check wants done. Press
Load Save again whenever you want fresh numbers.

CA, PA and hidden attributes stay off until you press **Hidden attributes** in the toolbar, because FM keeps them from you as well.
With that on, Ability chooses whether CA and PA show as numbers, as stars or not at all.

If FM is already running when you open FM Starship, the app asks you to save and quit it first. It never closes the
game for you.

**Shortlists** are FM's own shortlist files, in FM's shortlists folder. FM loads them with Shortlist > Load, and FM Starship
shows the ones FM saves there. A shortlist loaded into a save is FM's own copy, so a change you make to it in FM only reaches
the file when you save that shortlist again from FM. In FM Starship, right-click people in an open shortlist to take them off
it, or right-click a shortlist in the list to move it to the Trash.

## Inside FM (preview)

FM Starship can also run inside FM27, as an **FM STARSHIP** tab at the end of FM's own tabs in the top bar. Its screens are made of
FM's own interface elements and text styles, and its lists are FM's own player and staff tables. Names open FM's profiles, every
column sorts, FM's Back button returns to the list, and FM's right-click menu works on the rows.

The tab has these screens:

- **Dashboard:** young talent and the health check
- **Recommended signings** and **Bargains**, each with an Edit Search laid out like FM's own
- **Squad planner:** your first team, place by place, and the signings for the plan
- **Shortlists:** the player shortlists you've saved from the app
- **Players** and **Staff:** the app's own searches, with its filters

Like FM's own tabs, FM STARSHIP has an arrow beside its name that opens a menu of these screens, from any of FM's screens.
**Ability** and **Hidden attributes** are at the right of each screen's title row, and set the same settings as the app's toolbar.
Control-Option-S opens the app's own windows over FM, for everything else, including Settings. When FM is in a window rather than
full screen, its menu bar has an FM Starship menu too.

### Installing it

The app carries the plugin, so you don't need Xcode.

1. In FM Starship, choose **FM Starship > Add FM Starship to FM**. It puts the plugin and a small launcher app in
   `~/Library/Application Support/FMStarship/Plugin`, then shows a Steam launch option like this one, with a Copy button:

   ```
   "/Users/you/Library/Application Support/FMStarship/Plugin/FM Starship Launcher.app" %command%
   ```

2. In Steam, open Football Manager 27 > Properties > General > Launch Options, and paste it in. Steam doesn't let other apps
   set it, so this is the one step you do yourself, once.
3. Start FM from Steam and load your career. The FM STARSHIP tab appears after FM's own tabs.

Steam then starts the launcher in FM's place, and the launcher starts FM with the plugin. Starting FM from the app's Start Football
Manager button doesn't load the plugin. The app can still read a game started from Steam this way, without a restart.

Adding it is safe while FM is running: a game that's open keeps what it has, and the next start of FM from Steam gets the new copy.
When the app updates, it updates its copy of the plugin the next time it opens, and the launch option stays the same. To remove it,
choose **FM Starship > Remove FM Starship from FM**, then clear the launch option in Steam. Remove leaves the launcher in place, so
until you do, Steam still starts FM, without FM Starship.

**To build the plugin yourself**, run `Scripts/install-plugin.sh` in a copy of the source. You need Xcode and Homebrew's `zstd`, as
[CONTRIBUTING.md](CONTRIBUTING.md#getting-set-up) explains. It puts your own build in the same folder and prints the same launch
option. The app leaves a build of your own alone when it starts, and asks before Add FM Starship to FM replaces it.
`Scripts/install-plugin.sh --plugin-only` (with `--developer` if you want the developer tools) replaces only the plugin and leaves
the launcher, for quick rounds after a full install. `Scripts/install-plugin.sh --uninstall` removes the plugin and keeps the
launcher, as Remove does, so Steam still starts FM; `--uninstall-all` removes the whole folder, once the launch option is cleared.

### What to know

- **It's a preview.** It has only been tried on FM27 27.2.1.2536568 (15 December's update) and on the 27.2.0, 27.1.1, 27.1.0,
  27.0.1 and Launch Preview builds before it, with FM in full screen. It finds FM's interface by the names of FM's classes, methods
  and elements, which an FM patch can change, so it only starts on the builds of FM it has been checked on. **After an FM patch**,
  FM starts as normal without the tab, and the app tells you once. The tab comes back with the FM Starship update that lists the
  new build. Clear the launch option to play without it altogether.
- **It runs inside FM**, so if the plugin crashes, FM closes with it. Save your career before you try something new. If FM closes
  twice in a row before the tab has settled in, FM starts without it until the next FM Starship update, and the app tells you why.
  Add FM Starship to FM lets it try again sooner.
- **It never writes your save, and it doesn't patch FM's code.** It adds its screens to FM's interface through the IL2CPP API that
  FM's game code exports. But FM's own right-click menu on our rows acts in the game, as it does in FM's lists, so an offer or an
  approach made from it is real.
- **Hidden attributes works as in the app**, and the tab's switch is the same setting as the eye in the app's toolbar. With it off,
  the tables show FM's own scouting columns instead of CA and PA.
- It reads your save when you first open the tab, and again when you next open it after FM has loaded another save or moved on, so
  it never shows people from a save FM no longer has. It says it's reading until it's done.
- Players and Staff put the first 500 people a search finds in FM's table, and say how many were found.
- Shortlists only reads the files. Make and change shortlists in the app. Staff shortlists aren't there yet.
- The lists need FM's own player and staff tables, which the plugin takes from an FM screen that has one, such as your Squad or
  Club > Staff. Until you've opened one, they're plain lists, without sorting or right-click, and say so. After that, they're
  remembered until FM's next patch.
- The plugin never goes online, and it doesn't update itself. The app updates it, from its own copy.
- It writes what it does to `~/Library/Logs/FM Starship/plugin.log`. Please attach that file to a bug report about the plugin.

## Connecting an AI agent

FM Starship comes with `fmstarship-mcp`, a [Model Context Protocol](https://modelcontextprotocol.io) server, so an AI agent you
use, such as Hermes Agent, Claude Desktop or Claude Code, can ask about your save itself instead of you sending it exports and
screenshots. It can look at your squads and staff, anyone in the game with FM Starship's filters, one person in full, your
shortlists, your fixtures, results and league table with each player's minutes, rating, goals, assists, cards and xG in a match
and why the others didn't play, both sides' possession, xG, shots, shots on target and fouls in your recent matches, the
starting eleven and bench you've picked for the next match with a warning for anyone banned
or injured for it, FM's scout's predicted line-up of your next opponent, what's come into your inbox in about the last month
(injuries and how long, contracts running out, transfers and the fees agreed, contract clauses that came into force, fines, unhappiness, and each item's kind, date and sender), each player's season with league, cup and continental matches kept apart, and his recent matches by competition and opponent,
players' passes, headers, tackles, distance covered and other performance stats per 90 minutes or in total, ranked across a squad or a league,
each player's condition, sharpness, morale, playing time, suspensions, yellow cards toward a ban and home-grown status, each
competition's squad rules counted against your squad by FM's own rules, how your players have developed
between the times FM Starship read your save, and FM Starship's club, squad and staff overviews, recommended signings,
recommended staff and bargains.

- **It only reads.** It has no way to change anything in FM or your save, and it writes no files.
- **It stays on your Mac.** Your agent's app starts it and talks to it through stdin and stdout. It opens no network connection and
  listens on no port. Whatever your agent does with the answers is up to the agent and the AI service behind it.
- **It follows Hidden attributes.** With Hidden attributes off, the agent gets no CA, PA, hidden attributes or personality numbers,
  and can't search or order by them. It follows the setting as you last set it, in the app's toolbar or in FM Starship's tab inside
  FM, on every question.
- FM has to be running with FM Starship, from the app or with its launch option in Steam, with your save loaded. Otherwise it tells
  the agent what to do.

It's in the app, at `/Applications/FM Starship.app/Contents/MacOS/fmstarship-mcp`, and it updates with the app. If the app is
somewhere else, change the path below to match. The app also carries a skill, which tells an agent how to use the tools and read
FM's numbers: copy the `fm-starship` folder out of `/Applications/FM Starship.app/Contents/Resources/skills` to where your agent
keeps skills. Copy it rather than pointing your agent into the app, because an agent that edits its skills would break the app's
signature. Copy it again after an update to get any changes.

**Hermes Agent**: add this to `~/.hermes/config.yaml`, then restart Hermes.

```yaml
mcp_servers:
  fmstarship:
    command: "/Applications/FM Starship.app/Contents/MacOS/fmstarship-mcp"
```

For the skill: `cp -R "/Applications/FM Starship.app/Contents/Resources/skills/fm-starship" ~/.hermes/skills/`

**Claude Desktop**: add this to `~/Library/Application Support/Claude/claude_desktop_config.json`, inside `mcpServers` if the file
already has one, then restart Claude Desktop.

```json
{
  "mcpServers": {
    "fmstarship": {
      "command": "/Applications/FM Starship.app/Contents/MacOS/fmstarship-mcp"
    }
  }
}
```

For the skill, add the `fm-starship` folder as a ZIP file in Claude Desktop's skills settings.

**Claude Code**: run this once.

```bash
claude mcp add --scope user fmstarship -- "/Applications/FM Starship.app/Contents/MacOS/fmstarship-mcp"
```

For the skill: `cp -R "/Applications/FM Starship.app/Contents/Resources/skills/fm-starship" ~/.claude/skills/`

The first question after FM starts takes about 5 seconds on a big save, while the save is read, and so does the first question
after the game date moves on, when it's read again. The first question about a club's matches takes a couple of seconds more.
Other answers are instant. Fixtures and results are only given once a club's league results add up to its row in the league
table, and FM keeps each player's last 20 matches for a team, so an older match can miss players. That check has only been tried
on a league with one stage: in a league with play-offs, a split or groups it's unverified, and may switch them off. A match's
team stats come from FM's post-match news, which FM keeps for your club's matches of the last few weeks only, and not for every
match. It doesn't know when in a match the shots came, each shot's xG, FM's words for condition and morale, or squad
registration yet.

## Updates

FM Starship asks before it starts looking for updates, then checks GitHub about once a day, and you can check yourself with
FM Starship > Check for Updates. That's the only thing it goes online for, and nothing about your save is sent. It doesn't
check while Football Manager is running, because installing an update restarts FM Starship. You can turn this off in Settings.
Updates are signed, so a fake one gets refused. Builds you make yourself don't update.

## Screenshots

These come from a real save played in Norwegian, so formation names read the way FM shows them in that language.

**Squad planner**

![Squad planner](Assets/Screenshots/02-squad-planner.jpg)

**Best eleven**

![Best eleven](Assets/Screenshots/03-best-eleven.jpg)

**Optimized tactic**

![Optimized tactic](Assets/Screenshots/04-optimized-tactic.jpg)

**Player profile**

![Player profile](Assets/Screenshots/05-player-profile.jpg)

**About, with the credit and licence**

![About](Assets/Screenshots/06-about.jpg)

## How it works

An app can't read FM's memory from outside on a Mac: macOS refuses that for hardened apps, and a process that hands out
its own task port is killed by the kernel. So:

- **A small agent is loaded into FM at launch** (`agent/agent.c`, about 200 lines), through the
  `allow-dyld-environment-variables` entitlement FM27 ships with. No game file is changed, and the agent only
  exists for launches made from FM Starship. FM loads a copy from `~/Library/Application Support/FMStarship`, so
  replacing the app never touches the agent a running game is using.
- **The agent only answers read requests**, over a private Unix socket. The protocol has no write operation. It
  hooks nothing and patches nothing. This is a promise made by the code, not one enforced by the kernel.
- **Stale pointers are safe.** Reads report bad addresses as errors, and the socket cannot raise SIGPIPE in the game.

**The game's rules** ("would he join you", staff interest, season stats) are not reimplemented. FM's own compiled code
is run on a copy of its memory, inside an ARM64 interpreter (`Sources/CA64`), because ARM64 is what FM runs on a Mac.
All writes go to a private overlay that is thrown away after each call, so this code can never change your game or save.

**The plugin** (`Sources/StarshipPlugin`) is a library that FM's Steam launch option loads into the game:

- **Steam starts the launcher** (`plugin/launcher.c`) in FM's place. The launcher starts FM with the plugin in
  `DYLD_INSERT_LIBRARIES`, through the same entitlement the agent uses, and waits for FM to quit, so Steam still sees the game
  running. The plugin clears that variable as it loads, so nothing FM starts inherits it, and it does nothing in any process but
  FM's (`Sources/StarshipPluginStart`).
- **The launcher stops a crash loop.** Once FM Starship's tab has been in FM's bar for 10 seconds, the plugin leaves a mark
  beside itself to say its start went well. If FM crashes before that, whether at the main menu or while your career loads,
  however long you took, and does so at two starts with the same copy of the plugin with no good start between them, the
  launcher starts FM without it from then on. A crash after the tab has settled in doesn't count, nor does quitting FM
  yourself, nor a crash more than half an hour after starting with the tab still not in. It says why in the plugin's log and
  in `status.json` beside the plugin, for the app to show. A new copy of the plugin, from the app's update or Add FM
  Starship to FM, goes back in.
- **It reads the save from inside FM**, with the same reader, in about 2 seconds instead of about 100 through the agent. The
  rules run in the same sandbox. It carries the agent too, so the app and `fmprobe` can read a game started this way.
- **It builds its screens through the IL2CPP API** that FM's `GameAssembly` exports (`IL2CPP.swift`), on Unity's main thread.
  It makes FM's own interface elements and tables, gives them their style classes, rows and columns through FM's own methods, and
  gets clicks back through delegates of its own. FM's code isn't patched, and no game file is changed. FM keeps how our tables
  are sorted with its own interface settings, as it does for its own tables.
- **It never writes the save.** Anything that acts in the game is one of FM's own actions, chosen by the player from FM's
  right-click menu on our rows.

## What works

What FM Starship does on FM27 27.0.1 for Mac, and where each answer comes from. [Origins and credit](#origins-and-credit) says
more about where it began.

- **Began in FM Moleman:** reading players, staff and contracts; the rules for would join, roles, season stats, staff limits,
  preferred job and injury days; the Squad planner, though its tactic slots are FM Starship's; Recommended signings, Bargains,
  Recommended staff, Staff review, Compare and Open squad; My club; the filters, columns and search; and shortlists, snapshots,
  export and themes.
- **Began in FM Starship:** formation names, reading your tactic, the club dashboard, the Squad and Staff overviews, Best eleven,
  Optimized tactic, development curves and talent odds, and the in-game plugin.

| Feature | How it's done |
| --- | --- |
| Players, staff, attributes, hidden attributes, CA/PA, personality, traits | Read from memory |
| Contracts, clauses, loans, squads, injuries, values, currencies, budgets | Read from memory |
| Form, job preferences | Read from memory |
| Would join you (transfer and loan), staff interest | FM's own functions |
| Role stars, in and out of possession, at every position | FM's own functions |
| Season stats, board staff limits, preferred job | FM's own functions |
| Exact injury return days | FM's own function |
| Formation names, in the game's language | FM's own function |
| Your tactic: formation, roles with and without the ball, your XI and bench | Read from memory |
| Club dashboard: what needs a decision, who's coming through, what the health check wants done | Built on the answers above |
| Squad and Staff overviews: each place, how it stands against the league, and the best person who'd join | Built on the answers above |
| Best eleven: your tactic's places and roles with the best the club has in each, against your own picks | FM's own role ratings |
| Optimized tactic and roles: FM's 90 preset tactics fitted to your squad | FM's own files and role ratings |
| Development curves and talent odds: each young player's likely peak, and the odds of getting close to PA | Measured from every player in your save |
| Squad planner: one row per slot in your tactic, cover, best position and role | FM's own role ratings |
| Recommended signings, Bargains, Recommended staff, Staff review, Compare, Open squad | Built on the answers above |
| My club: health check, set pieces, loan out, development, training | Built on the answers above |
| Filters, columns, search, units | In the app |
| FM shortlists both ways, snapshots, export, themes | FM's own shortlist files. Snapshots use FM Starship's own format |
| The FM STARSHIP tab inside FM, with FM's own player and staff tables (preview) | FM's IL2CPP API |

Help > Compatibility shows what is working on the build you have.

## After an FM patch

Records are found by class name, so the reader usually keeps working. Its offsets are all in
`Sources/StarshipCore/Reader/MacLayout.swift`. If they move, Load Save's self-check fails and FM Starship warns that
the numbers on screen may be wrong.

Players FM has also given a staff record, which it does for most players from about 30 and for player-coaches, are a
third class, `ACTUAL_PLAYER_AND_NON_PLAYER`: a player's record, then a member of staff's, around one person.
`MacLayout.PlayerCoach` says where the staff part, the person and the identity start. Those are the class's offsets to
top, negated, which `tools/match_builds.py` prints under the reader's classes (0, -0x278, -0x370, -0x480 on 27.1.0). If they
change, change `PlayerCoach` to match. The self-check doesn't notice these people going missing, so after a patch, check
that well-known players in their thirties are still found.

The rule functions are found by address, which only holds for one build. `RulesEngine` compares a fingerprint of
`game_plugin` and **refuses to start on any other build**, so those features switch off rather than give wrong
answers. To bring them back, find the new values for the `Mac27` constants in
`Sources/StarshipCore/Emu/RulesEngine.swift`.

**Match the new build to the old one by code, then check each value.** Keep a copy of `game_plugin` from the build
`Mac27` was made for, because Steam replaces it when it patches FM, and run:

```bash
python3 -I tools/match_builds.py OLD_GAME_PLUGIN NEW_GAME_PLUGIN
```

It takes the old values from `Mac27`, only reads the two files, and takes about half a minute. A patch adds and removes
functions, so they can't be paired by their place in the list. They're paired by their code instead, with addresses
blanked out, so a function that only moved still matches. Then each value is checked by what it is:

- **A function** is proven when its code is the same and so are the constants it loads. Callers whose own code didn't
  change must call the new address too, which also finds a function that was recompiled.
- **A global** is what the same instruction uses in every unchanged function that used the old one.
- **A vtable slot** is read from RTTI: the slot must hold the same function, with the same code.
- **The staff slots** are counted from FM's own calls through `staffNumbersGlobal`, which must be the same in both builds.

Each value ends **FOUND**, proven by code that didn't change, **CHECK**, found but its code changed, or **MISSING**.
FOUND values can go straight into `Mac27`. Check each CHECK by hand first:

- Compare the two functions' code, for example with `xcrun llvm-objdump -d --start-address=… --stop-address=…`.
  "The same instructions in another order" means the compiler moved blocks around, so check that each branch still
  leads to the same result, such as every case of a switch.
- Recompiled code can't be compared line by line. Run both versions on the same inputs, or check the feature in FM:
  role stars on a player's profile, or `fmprobe shapenames` for formation names.
- Find a MISSING value the old way, below.

On 27.0.1.2494769, 21 of the 24 values were FOUND. `statusFunction` (a switch's blocks reordered),
`roleListInPossession` and `shapeName` (both recompiled) needed checking by hand. A note that a value calls a function
whose code changed doesn't count against it, because the rules engine runs FM's new code as it is. The tool also checks
the reader's classes, their base-class offsets and the code that builds their vtables. That's a good sign, but only
Load Save's self-check proves the reader.

When a value can't be matched: the binary is stripped, so the method is to **run every function through the sandbox
and keep the ones that reproduce an answer the game has already stored**. Crashes and wild jumps only stop one emulated
call. `tools/scan_a64.py` extracts the function list, and `fmprobe hunt` / `fmprobe huntmore` do the search. This is
how each value was first found:

| Value | How it was found |
| --- | --- |
| `fingerprint` | First 16 hex digits of the SHA-256 of the arm64 slice (`fmprobe fingerprint`) |
| `interestSlot` | `GAME_ACTUAL_PLAYER` vtable; calls with `w3` = 3 or 4 through `ldr x8, [x8, #0xf0]` |
| `interestManagerGlobal` | The `adrp`/`ldr` just before those calls |
| `statusFunction` | The `bl` just before them, followed by `cmp w0, #7` |
| `staffRuleSlot` | Last slot of `PERSON_NON_PLAYER_INTERESTED_FILTER_RULE` |
| `statFunction` | Called most often with `w1` = 84 (Apps) and `w2` = 5 |
| `statsContainerSlot` | The vtable call producing `x0` at those sites |
| `roleInPossession`, `roleOutOfPossession` | `fmprobe hunt ip` / `oop`: the player's stored best role must outrank every other |
| `roleBand` | Right after the in-possession rating; takes (player, rating, team, out) |
| `roleListInPossession`, `roleListOutOfPossession` | `huntmore rolelist3`: most players' top role is in the list for their position |
| `preferredJob` | `huntmore job`: staff with one clear favourite job |
| `injuryInfo`, `bagSet`, `bagClear` | The function that uses key `0x50504d69` with a 4-argument signature |
| `staffNumbersGlobal`, slots | `fmprobe huntlimits`: the per-team tables must add up to the club's real staff |
| `staffModeFlags` | The two bytes the staff-number functions compare against 2 and 3 |
| `shapeName` | Takes eleven sorted place numbers in `x0` and returns a string through `x8`. `fmprobe shapenames` shows when it's right |
| `preferencesGlobal`, `staffAttributesKey`, `preferenceCategory`, `preferenceScope`, `preferenceBool`, `preferenceStore` | FM's getter for the preference key FM registers with the string `display_non_player_attributes_as_numbers` (new in 27.2.0) is the one of its three readers that does nothing else. It loads FM's preferences object from `preferencesGlobal`, makes a yes/no default of false (whose class it loads from `preferenceBool`), and asks FM's preference lookup for the key at `staffAttributesKey` in the category at `preferenceCategory`. The lookup checks `preferenceScope`'s category. `PreferenceReader` follows the same lookup in memory (`MacLayout.Preferences`). When FM would go on to its preferences folder, it reads the one file FM would, read only: the folder comes from FM's store for it, whose vtable is `preferenceStore` (built where FM sets up its preferences object), and the file is the key's name with `.xml`. `fmprobe staffprefs` shows where it is |
| `staffAttributeWord`, `translationsGlobal` | FM's word for a staff attribute, called by FM's staff attribute text when that answers words, with (value, woman). It isn't run: `StaffAttributeText` reads its eight bands from its code, each a `cmp` against 20, 18, 15, 12, 10, 7 and 4 and then the text it asks FM's string lookup for, moved into `w1` in two halves, the last band with no `cmp`. `translationsGlobal` is the global it passes to the lookup, whose table holds the game's language (`MacLayout.Translations`). The texts come from FM's `languages.fmf` in FM's bundle, read only by `LanguageFile`. `fmprobe staffprefs` prints the bands, the language and the words, and Help > Compatibility the words read |
| `conditionSlot`, `sharpnessSlot` | `ACTUAL_PLAYER` vtable slots whose code is `ldrsh w0, [x19, #0x254]` (condition) and `#0x250` (sharpness) after a call through `GAME_ACTUAL_PLAYER` slot 0x278 |
| `trainedAtClub`, `trainedInNation` | The two `bl` targets in slot 2 of `OWN_PLAYER_RULE_PLAYER_IS_HOMEGROWN_PLAYER_FOR_CLUB`, which answers 2 for the first and 1 for the second |
| `disciplineGlobal` | The global FM's code reads `GAME_DISCIPLINE` through, as `[[global] + 0x158] + 0x70` (`MacLayout.Discipline`). The object at the end has `GAME_DISCIPLINE`'s vtable, the one a vtable scan finds |
| `countUntilNextBan` | Called in a loop over a player's `PLAYER_BOOKING_COUNT`s by FM's "one booking from a ban" check (`+0xd6d7b0` on 27.1.0, which takes a `db::COMP` and flags an answer of 1; the strings `TSF_UPCOMING_SUSPENSION` and `PLAYER_HAS_HIGH_NUMBER_OF_BOOKINGS` are a lead to it, not checked). Takes (discipline, count, rules index, out left, out length, fixture, out count, out last ban) with `[-1, 0, 0, 0]` on the stack. `BookingsReader`'s check is the test: its count must be the one read, and the latest ban for bookings must have come at its last step |
| `squadRuleValue` | `PLAYER::get_squad_selection_rule_value`, on FM's eligibility path. Takes (player, rule type, team, -1, -1, squad-selection group, `db::COMP`, 0) with eight zeros on the stack and answers 0 or 1. `SquadRulesReader`'s check is the test: squad size must count everyone at the human clubs, and the home-grown types must agree with `trainedAtClub` and `trainedInNation` for each of them |
| `squadRuleNames`, `squadRuleDirections` | FM's own tables of {C string, value} pairs: every squad-rule type's name (`max_squad_size` is 9, and the table ends at 65535), and `less_than`, `equals`, `more_than` for -1, 0 and 1. Found by their strings in the image |

The optimizer reads FM's own tactic data from `game_plugin.bundle/Contents/Resources/shared/data/simatch.fmf`, so it follows
patches: the `.tac` presets, `styles.xml` (favoured attributes, preferred roles, features of play) and the role complexity
table. `FMData` reads the container and `.tac` format, and `swift test` checks them against the installed game. Fit is this
app's own blend, not an FM number; the tactics, roles, stars, attributes and complexity are FM's. A preset's role only changes to
one FM uses in that place in that style, and only if FM's presets put it next to the neighbouring roles.

The plugin finds FM's interface by name: classes, methods and fields through IL2CPP's metadata, and elements and style classes
in FM's live interface. A patch that renames them can stop the tab appearing or a screen opening, and `plugin.log` says what it
couldn't find. Built with `Scripts/install-plugin.sh --developer`, the plugin writes FM's live interface out with
Control-Option-D, which is how those names were found. [CONTRIBUTING.md](CONTRIBUTING.md#working-on-the-plugin) covers the other
developer tools.

The plugin also **stays out of any build of FM nobody has checked**: no tab, no menu, nothing hooked, one line in `plugin.log`,
and a `status.json` beside it that the app reads to tell the player. A build is FM's version with `GameAssembly`'s UUID
(`dwarfdump --uuid` on `fm.app/Contents/Frameworks/GameAssembly.dylib`, the arm64 one). A developer build, from
`Scripts/install-plugin.sh --developer`, starts anyway, which is how a new build gets checked. Once every plugin screen has
worked on it, add the build to `CheckedBuilds.list` in `Sources/StarshipCore/Memory/CheckedBuilds.swift`, and players get the
tab back with the next update.

FM Starship's own parts, and how to check them after a patch:

- **Your tactic** is read from `TACTIC_EDIT_SESSION` objects, with offsets in `MacLayout.Tactic`. If they move, the planner
  falls back to its ten position groups, and Help > Compatibility says so. To find them again, search memory for your
  XI's player indexes in order (`fmprobe cluster`), then see which class holds them (`fmprobe census`, `fmprobe fields`).
  `fmprobe tactic` prints what the app read. Stars are the check: FM's tactics screen shows the two phases' average, rounded up.
  The array holds 26 player indexes: the XI, then the substitutes in bench order, with the gaps the tactics screen keeps. FM
  names only as many substitutes as the competition allows, from the top (9 in Eliteserien and the Norwegian cup on 27.1.0).
  The MCP server's `selection` reads the array again where the read found it, as the user can change the line-up without the
  date moving, and checks that nobody is in it twice and everyone in it plays for the club.
- **Why a player didn't play** is the reason byte of his form entry (`MacLayout.FormEntry.reason`): 12 named on the bench and
  not brought on, 0 left out of the matchday squad, 5 suspended, 6 injured. On Molde's save every first-team player had an entry
  for every match, and these matched three matchday squads FM still held in memory. 4, 13 and 0x4c (seen the match after an
  injury) aren't known, so they go out unmarked.
- **The next opponent's predicted line-up** is FM's opposition report, the news item `SCOUT_TEAM_REPORT_NEWS`, swept for when
  `selection` is asked (`SelectionReader`). It holds a `GAME_TACTIC_INFO` whose array reads as ours does, and its date at +0x88.
  Nothing found in it names the team, so the server takes the newest report whose eleven mostly plays for the next opponent,
  dated after the last match with them and by the day of this one. It's the scout's prediction, not the AI's pick.
- **The inbox** is a vector of news items off the user's manager record, `HUMAN_NON_PLAYER` + 0x350 (`MacLayout.Inbox`), read
  by `InboxReader` each time `inbox` is asked, as items come in without the date moving. FM stores no text for an item: its class
  says the kind, and a header common to every item has the sender (+0x78, with the job at +0x9a), the date (+0x88), the addressed
  team's index (+0x8c) and FM's rising counter (+0x90). Past the header each class has its own fields, and FM Starship reads them
  only for the classes in `MacLayout.Inbox` whose fields were the same on every item of them on Molde's save; the others go out by
  kind, date and sender. A contracts-expiring item's people are a vector of pointers to small records, each starting with the
  person's club and holding their database index at +0x28, with no date; the tool gives the contract the person has now. A
  contract add-on activated points at a record of the club and a vector of add-ons, each the player's identity and, at +0x1c, the
  8 bytes of the clause exactly as his contract's clause list holds them (amount, count, code). Only code 10 is named: goals in
  the season, from one item that came the day after the player's 10th league goal of the season. A transfer offer confirmation
  holds the person at +0x2b0, the user's team at +0x2f0, the other club's team at +0x320, and the fee four times from +0x3a4,
  the amount FM's transfer history (`TRANSFER_TIMELINE_EVENT` +0x54) keeps for the move; the fee is given only when all four
  agree, and the club only when the teams are the user's and another's. An
  item for no team (+0x8c all ones) is FM's own news item copied in, and on Molde's save every one named the club's team or a
  player (bans, call-ups, scouting). The list is checked as a whole, and switched off with the reason when it fails: every item
  one of FM's objects, the counter rising, dates never going back or past the game date, and every item for one of the club's
  teams or for none; and an injury report's length must match the player's own record. On Molde's save FM kept 150 items, 26 days; whether 150
  is a limit isn't known, so the answer always says when its window starts. No read or unread flag was found.
- **Squad rules** are each competition's `FIXTURE_RULES` (`MacLayout.FixtureRules`), reached as FM's import code writes it:
  `ACTUAL_COMP` + 0x49 picks an entry of `[[ACTUAL_COMP + 0x388] + 0x1f0] + 0x60`, -1 for none, and that entry's +0x70 is a
  vector of `SQUAD_SELECTION_RULE`s, each a type, a limit and a direction. `SquadRulesReader` names the types from FM's own table
  and asks FM's `squadRuleValue` whether each player counts. On 27.1.0, Eliteserien held a squad of 20 to 30, at most 25 on
  professional or part-time contracts and 5 on youth or amateur contracts, at least 16 trained in Norway up to 21, at most 9 not
  home-grown and at least 2 trained at the club; the Champions League, Europa League and Conference League shared at most 25,
  at least 8 trained in the nation between 15 and 21, at least 4 of them at the club, and at least 2 goalkeepers; the cup had
  none. FM kept no registration list for Molde, so which players FM counts isn't known: the MCP server's `squad_rules` counts
  each rule for the first team and for the whole club, gives a standing only where the two agree, and never says who is
  registered. The read is switched off with the reason when a rule set doesn't carry its own entry (+0x120) and owner
  (+0x88), when FM's tables don't read back as FM's, or, for the counts alone, when FM's values disagree with squad size or FM's
  own home-grown tests for the human clubs' players. The direction is read as at most, exactly and at least: Molde's squad sat
  exactly on three limits, which a strict "less than" would make breaches.
- **Squad overview and Staff overview** are `OverviewReport`s: each place, how it stands against the league, and the best
  person who'd join. Staff jobs come from FM's own board table, `StaffLimits.Club`. Its entries were matched to jobs by comparing
  them with who holds each job at 600 clubs, which `fmprobe staffmap 7 600` repeats if a patch reorders them.
- **Development** comes from the save, not from a rule of thumb: `DevelopmentCurve` measures how much of their PA players of each
  age have reached, across the world, and projects each young player along their own line. `fmprobe agecurve` prints those lines.
  It also measures the odds of getting close to PA by Determination + Professionalism + Ambition, and by Injury Proneness, from
  everyone aged 25-29. `fmprobe hiddencsv` dumps the numbers behind that. Nothing about this is a formula from the game: the growth
  routine wasn't found. What the code does show, on 27.0.0.2493426: player creation at `game_plugin+0x112c0e4` gives high-PA
  players a floor for those three stats (PA 125+ 8, 150+ 10, 175+ 12) unless a roll skips it, and `+0xd34458` is a one-off jump
  of 10-20% of CA, capped by PA.
- **Formation names** are FM's, and nothing here works them out. `RulesEngine.shapeName` runs FM's own routine, which answers in the
  language the game is set to, so a custom shape gets its name too. `fmprobe shapenames` tries it on FM's built-in formation table.
  When the rules are off, `TacticLibrary` falls back on the presets in the player's own install, whose file names carry the names
  (`4--4-2-3-1 DM AM Wide _ 4-4-2 2DM - gegenpress.tac`), and a shape no preset uses gets a plain count of its lines: `4-1-1-4-0`.
  The routine reads a language file from disk for an Asymmetric name, which the sandbox can't do, so lopsided shapes are counted too.
- **Fixtures, results and league tables** are read by `FixturesReader`, on the first question about a club, not with the save.
  It sweeps memory for the `sicomps::FIXTURE` and `FIXTURE_RESULT` objects naming the club's team, and reads the league's table
  through `TEAM → COMP → sicomps::ACTUAL_COMP → LEAGUE_STAGE`, with offsets in `MacLayout`. Its self-check is the table: the
  club's league results this season must add up to its row, or fixtures, results and the table switch off. The table is the
  league stage whose rows hold the club, and only fixtures of the stage most of the club's league fixtures that season share are
  added up, a stand-in until it's known which table a fixture's `STAGE_NAME` belongs to. Leagues with several stages (play-offs,
  splits, groups) are unverified: one look with `fmprobe fx` on such a save would settle it. Attendance, kick-off and aggregate
  aren't covered by the check, so they're only read on the build of `game_plugin` that `Mac27.fingerprint` names. A player's matches
  come from the same record as his form. `tools/match_builds.py` lists these classes among the reader's. To find them again,
  `fmprobe humanteams` gives each human club's team, and `fmprobe fx TEAM` reads that team's matches and table, and runs the
  self-check.
- **A match's team stats** are read by `MatchStatsReader`, when `results` is asked about the user's club. FM keeps them only in
  a summary inside each post-match news item about the club (`MATCH_REPORT_NEWS` and others), so only for the last few weeks'
  matches. The sweep finds the summary by its shape, with offsets in `MacLayout.MatchSummary`: the club's team, the opponent's
  team, and possession that adds up to 100. Its date comes from the match's `FIXTURE_RESULT` where the copy points at the
  match's `GAME_MATCH_STATS`, else from the `SCORELINE` before it. Its self-check is per match: the club's shots, on target,
  fouls, goals (less own goals for it) and xG must be what its players' match records add up to, xG within 0.01, both goals
  the score, and the opponent's xG what the club's goalkeepers faced. The opponent's shots, on target, fouls and possession
  aren't covered by it, so the summary is only read on the build that `Mac27.fingerprint` names. `fmprobe matchstats TEAM` lists
  what the reader finds and runs the check.
- **Players' state** is read with the save: condition, sharpness, the day FM last brought them up to date, and morale from the
  player's record, playing time happiness from his contract, and bans as FM stores them, from the same head read of the record
  that holds his injuries, with offsets in `MacLayout`. That costs the read two more reads for each ban, and `clock` logs its
  time as "player state". Each field has a self-check: when more than one player in a hundred at a club has a value it can't
  have (condition or sharpness outside 0-10000, morale outside 1-20, playing time outside -100 to 100, a ban with no real date),
  or a big save has only one value, or no ban at all, that field is off for the read. Condition is at +0x254 and sharpness at
  +0x250: they were told apart right after a match, when FM writes both for everyone who played, condition falling with the
  minutes and sharpness going to 100, as the user's screens agreed. Before a match the two can be within 0.1 of each other, so
  check them after one. On any day but the one they were brought up to date, they come from FM's getters (`conditionSlot`,
  `sharpnessSlot`), and are off without the rules engine. On 27.1.0 the getters gave the stored values unchanged for players
  FM last updated days before, so for other clubs' players they're FM's last update. The MCP server asks the getters for 50 players brought up to date today, which must give
  the stored values: if not, a slot or an offset has moved, and condition and sharpness are off. FM can play a match without the
  date moving, so the MCP server reads each player's state again for each answer about him (`GameReader.refreshState`), with
  the read's verdict still deciding what's on. Home-grown status is FM's own two tests. `fmprobe state [CLUB]` prints all of it
  for one club, with the stored fitness beside the getters', and runs the getter check.
- **Season stats by competition** are FM's own stats function (`RulesEngine.seasonStats`) asked for scopes other than the club
  total (5): 1 is the league, 2 the cup and 3 the continental competitions, at the club the player plays for now (his loan club
  while on loan). On 27.1.0 the three add up to the club total, and the Norwegian cup's and the Champions League's matched the
  matches FM keeps for each of Molde's players; other cups and continental competitions weren't checked. Friendlies (0, which
  also held the U19 cup) and internationals aren't split out: for one player FM showed 6 internationals this season, the six it
  keeps, where scope 4 gave 8 and scope 7 gave 4. A stats call that fails shows as "not available", not as no matches. The MCP server asks for each again when it answers, as FM can play a
  match without the date moving. A player's recent matches come from his form record, which only holds a competition's database
  index: `FixturesReader.competitionNames` names every competition with a fixture in memory in one sweep, and a reserve league
  that has none is named by the team's own league. `League stats` names the league from the player's newest league matches
  FM keeps at the club he plays for now, no more of them than scope 1 counts, leaving out youth teams (U23 to U18, whose
  league was in no scope on Molde's save), and stopping at the oldest match of a team whose list is full. `fmprobe scopes [CLUB] [detail]` prints scopes 0 to 7 next to each player's
  matches this year by competition, so a patch that renumbers them shows.
- **Player stats** (the MCP server's `player_stats`, and `Performance stats` in `person`) are the same stats function asked with
  FM27's own ids (`RulesEngine.playerStatIDs`): the ones FM's own player stats ask for under each stat's name, for one scope
  and only the players asked about, never in the read of every player. On 27.2.0 each per-90 id was the total × 90 / minutes
  and each ratio the stat over its attempts for every player with minutes in Spain's top men's and women's leagues (1,220 of
  2,330), except that FM gives no distance per 90 under 90 minutes, and shots, shots on target, fouls, goals and minutes
  matched Barcelona's match records. FM's player stats leave a goalkeeper's (goalkeeping rating 15 or more) headers, tackles,
  clearances and blocks out, as those ids hold his saves. A call takes about 2 µs: every stat of those 2,330 players took
  0.24 s. `fmprobe playerstats CLUB` prints a club's first team in each scope and runs those checks, so a patch that moves an
  id shows.
- **Match load** is FM's "N kamper (M/90·N minutter) siste 14 dager": a player's kept matches dated today − 14 days or later
  that he played in, and his minutes, summed by the MCP server from his form record with no more reads. It matched FM for two
  players on 12 Sep 2029; whether FM counts friendlies wasn't settled then.
- **What a ban is for** is worked out by `PlayerStateReader`, only when the MCP server answers about a player, so the app's and
  the plugin's reads don't pay for it. FM hangs a ban on an association and one of its rule sets, which can cover several
  competitions, and doesn't say which rule set is which, so this is FM Starship's reasoning rather than FM's. A red card's match
  names its competition. A ban for bookings takes the competition of the match the player was last booked in, in the week up to
  the ban, when that's his team's league or a competition a red card names; else what other bans under the same association's
  same rule set were for, among the competitions his team plays in, where that leaves one. A rule set that has given a ban in a
  team's own league is taken as that association's league rules, so another ban under it from the association of his team's
  league (as FM's bans show it, else of his club's nation) is for his team's league. What's left says "competition not known".
  The squad rows count only bans for a competition his team plays in, its league or one in his recent matches for it, as FM's
  squad screen does; `person` has the rest.
- **The dashboard** is `ClubDashboard` plus the two overviews, which it starts itself so their answers are ready when you open them.
- **The look** lives in `AppColors` (colours by job, from a `Theme.Palette`, or the system's for the System theme), `DesignSystem.swift`
  (panels, pills, `Flow`, range bars) and `TableSupport.swift` (both grids). DESIGN.md is the reference. Grids never cut text off: `AnalysisGrid`
  wraps sentences, then scrolls sideways, and `PeopleTable` fits columns to a sample of the rows once per list. `PitchPlan` places cards on a
  pitch without any UI, so `swift test` can hold every shape FM ships to having no overlaps.
- **Currency** comes from `selected_currency` in FM's preferences. It counts a 66-entry list of FM's own, held at
  `game_plugin+0x56c0860` on 27.0.0.2493426 as 32-byte entries of (double rate, ...), which is how `Units.fmCurrencies`
  was named.

`tools/run-emutest.sh` proves the interpreter still matches the real CPU, so run it after any change there.
`swift test` covers the shortlist and export file formats and the tactic logic.

## Layout

| Path | What |
| --- | --- |
| `agent/` | The library the app loads into FM, also built into the plugin |
| `plugin/` | The launcher Steam starts in FM's place |
| `Sources/CA64` | ARM64 interpreter, verified instruction-for-instruction against the real CPU |
| `Sources/StarshipCore` | Memory access, RTTI, the reader, the data model, the rules engine |
| `Sources/StarshipSearch` | Columns, filters, units, settings |
| `Sources/StarshipAnalysis` | Recommendations, planner, bargains, club reports |
| `Sources/StarshipFiles` | Shortlists, snapshots, export, themes |
| `Sources/FMStarship` | The app's screens, shared by the app and the plugin |
| `Sources/FMStarshipApp` | The app's entry point, its updater, and Add FM Starship to FM |
| `Sources/StarshipPlugin` | The plugin: the IL2CPP bridge, FM's tables, and the screens inside FM |
| `Sources/StarshipPluginStart` | Starts the plugin, only inside FM |
| `Sources/fmprobe` | Developer probe |
| `Sources/StarshipMCP` | The MCP server for AI agents: the protocol and its tools |
| `Sources/fmstarship-mcp` | The MCP server's entry point, which the app carries |
| `skills/fm-starship` | The skill for AI agents that the app carries |
| `Assets` | The app icon and the README's screenshots. `Scripts/make-icon.py` draws the icon, and needs `rsvg-convert` |

Building needs Xcode and Homebrew's `zstd` (`brew install zstd`). It is linked statically, so the finished app has no
Homebrew dependency. `Scripts/release.sh` makes the signed, notarized disk image and the update feed; the top of that script
says what they need.

## Known limits

- FM keeps some B teams (in Spain and the MLS, for example) as clubs of their own. Best eleven counts a club's players there, but
  other screens show them as on loan, the way FM's data has them.
- Rule functions are tied to one FM build, so expect those features to switch off for a while after each patch.
- The plugin is a preview, with its own limits, listed under [Inside FM](#what-to-know).

## Contributing

Bug reports, fixes and ideas are all welcome, and a lot of the work doesn't need FM27. [CONTRIBUTING.md](CONTRIBUTING.md) explains how to
get set up, and the [good first issues](https://github.com/FMStarship/FMStarship/labels/good%20first%20issue) are the place to start.
Questions go in [Discussions](https://github.com/FMStarship/FMStarship/discussions). If you use an AI coding agent, point it at
[AGENTS.md](AGENTS.md).

## Licence

FM Starship is source available under the [PolyForm Noncommercial License 1.0.0](LICENSE.md). You can read, use and change it for
free for any noncommercial purpose, but you can't sell it or use it commercially. It isn't an open-source licence in the strict sense.
Much of the code comes from FM Moleman and is shared here with its author's permission.

## Disclaimer

Not affiliated with or endorsed by Sports Interactive or SEGA. Football Manager is a trademark of Sports Interactive
Ltd. No game files, assets or game data are included. Use at your own risk.
