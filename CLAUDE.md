# Once a Knight

A remake, in command-line MiniScript, of Joe's unfinished mid-1980s
Applesoft BASIC text adventure.  You wake as an undead skeleton in a
castle dungeon and must rebuild yourself into a living knight.  The tone
is wry and jokey, Infocom-style.

## Layout

- `oak-ms/textAdventure.ms` -- general text-adventure library (no game
  code in it).  Our own fork: change it freely; it is separate from the
  copy that ships with Mini Micro.
- `oak-ms/saveLoad.ms` -- saving and restoring, on disk or in memory; prints
  nothing and knows nothing about adventures.  `textAdventure.ms` imports it
  and has the SAVE, RESTORE and RESTART commands.
- `oak-ms/ui.ms` -- what only Mini Micro can show: the status bar and
  background sounds.  Has a `miniMicro` device and a `mock` one for the
  command line; see "The Mini Micro UI" below.
- `oak-ms/game.ms` -- Once a Knight itself.  So far: all 55 rooms and
  their plain paths, plus four new ones for the ending (56-59), the castle's things and puzzles, and the town's
  shops and people; it doubles as a test bed for library features.
- `oak-ms/strings.txt` -- the game's longer text (room and object
  descriptions, long messages), loaded as `strings`; see below.
- `oak-ms/minigame.ms` -- the McSlop cooking mini-game, for Mini Micro only
  (it needs `TextDisplay`, so command-line MiniScript can't run it; Joe
  tests it).  `minigame.play` runs a shift and returns the pay; run the
  file by itself to try it.  `ui.ms` imports it, only in Mini Micro.
- `oak-ms/gargoyle.ms` -- "The Greedy Gargoyle", the library's original
  demo puzzle; kept as a regression test.
- `play.sh` -- play a game one turn at a time (see below).
- `ai_play.py` -- have an OpenAI model playtest the game (see below).
- `run_tests.sh`, `tests/*.cmds`, `tests/*.expected` -- walkthrough tests.
- `reference/Once a Knight — Design Doc.md` -- map, characters, objects,
  puzzles with solutions, original engine notes, gaps.  Start here for
  anything about game content.  This file is the only copy: keep it
  up to date in the same change as the code it describes.
- `reference/Applesoft-source/` -- the original disk files.  `PARSER9.TXT`
  is the main program as text (CR line endings, some high-bit chars).
  `*.INFO` are the room/object/character tables; `*.DESC` and `EFFECTS`
  hold the prose in 207-byte random-access records, chained by a
  trailing `NNN@`.
- `reference/ConvertedData/*.txt` -- the same prose already joined into
  full text, one numbered entry per record (CR line endings: read with
  `tr '\r' '\n'`).  Use these when porting room/object/character text.

## Running and testing

- Run a game: `cd oak-ms && miniscript game.ms`
- Play turn by turn: `./play.sh <command>` appends the command to
  `.play/session.txt`, replays the whole session from the start, and
  prints only that command's output.  `./play.sh --new` starts over,
  `./play.sh ""` sends an empty line (needed once for "[Press Return.]"),
  `./play.sh --transcript` shows everything.  `GAME=oak-ms/gargoyle.ms`
  plays another script.
  - Because it replays, a code change can change what earlier moves did.
    Start a `--new` session after changing the game.
  - Joe prefers that playtesting show genuine exploration: don't use
    `--undo` to hide wrong guesses unless asked.
- Playtest log: failed commands and `*` comments typed during play go
  to `playtest-log.txt` (git-ignored; `game.ms` calls `enableLog`,
  tests set `TA_LOG=0`).  When asked to triage, move real problems
  into `playtest.md` as checklist items, with a suggested fix, then
  delete the log.  When fixing an item, check it off and add the
  command to a test walkthrough.
- AI playtests: `./ai_play.py [--model NAME] [--seed N] [--turns N]` lets an
  OpenAI model play, over the API, as an independent tester.  It sees
  only what the game prints; keep it that way (no hints or design notes
  in its prompt, beyond Joe's advice to SAVE now and then), and CHEAT is blocked.  Each run's transcript, commands,
  game log and review go in `playtests/DATE-seedN/` (git-ignored); triage
  its `log.txt` like the playtest log.  Besides its own notes page, the
  model has a numbered list of leads, which the script keeps for it and
  shows it every `LEADS_EVERY` turns.  `--brooch-value N` sets what the
  brooch sells for (`broochValue` in `game.ms`, by way of
  `OAK_BROOCH_VALUE`); the default 45 can't win without CHEAT, but 60
  can.  `--resume [FOLDER]` replays a stopped run and carries on; it
  refuses if a game change makes the replay end differently.  Joe runs
  it: it costs money and needs his API key.  It finds the end of a turn by the `>` prompt or
  "[Press Return.]", so tell it about any new kind of prompt.
- Tests: `./run_tests.sh` replays each `tests/*.cmds` (first line
  `# game: FILE`) and diffs against `tests/*.expected`.  After an
  intended change, check the new `tests/*.out` by eye, then
  `./run_tests.sh --update`.  Run the tests after every library change.
- Both scripts run the game with `TA_FAST=1` (skips `pause`) and
  `TA_SEED` (the library seeds `rnd` with it), so output must be
  deterministic.  Random events are fine -- use `rnd` -- but never make
  output depend on wall-clock time.
- Seeds: `./play.sh --new 42` starts a session with seed 42 (default 1);
  `./play.sh --seed` shows the seed, `./play.sh --seed N` changes it and
  replays.  The seed is stored in `.play/session.seed`.  A test picks
  its seed with a `# seed: N` line in its `.cmds` file (default 1).  To
  test a random event both ways, write two tests with different seeds.

## Library design (textAdventure.ms)

- Prototype classes: `Object` > `Room`, `Exit`, `Thing` > `CountableThing`
  (> `Money`), `Liquid`, `Container`, `Character`, `Player`.  Build
  objects with `new`, then set `name`, `altNames`, `desc`, and `moveTo`
  a location.
- `parseInput(line)` turns a line into a list of simple lowercase command
  strings ("put key in robe"): splits on . , ; and AND/THEN, lets a
  verbless command borrow the previous verb, drops articles, expands
  abbreviations, keeps "quoted text" intact, and turns "Hans, wait"
  (a first segment that isn't a verb) into "tell hans to wait".  A name
  with an AND in it goes in `phraseNames` ("sticks and weeds").  A
  new verb must be registered with `addVerbs` or the parser treats it
  as an object and glues the previous verb onto it.
- `dispatch(cmd)` offers the command to each object (room contents, then
  inventory, then the room, then `Player`) via `handleCommand(cmd, pass)`,
  in two passes; first to return true wins.  Game-specific behavior =
  override `handleCommand`, `contain`, `canGet`, etc. on that object.
- Helpers for handlers: `match(verbs, cmd)`, `matchPrep(verb, prep, cmd)`,
  `obj.matches(verbs, cmd)` (also sets "it").
- Shared state lives in the `state` map (`it`, `turns`, `done`,
  `pendingVerb`, ...), never in loose globals: games copy the library's
  names into globals, so a plain variable would not stay in sync.
- Per-turn behavior: `addDaemon obj`; `obj.tick` runs after every turn.
  `state.lastExit` is the exit the player took this turn (or null), for
  followers like Hans.
- Other hooks: `obj.hear(said)` (called on everything in the room, and
  everything the player carries, when the player speaks), `obj.useWith(tool)` ("use X on Y"; return false
  if it makes no sense), `obj.hide thing` + `obj.search` (hidden things
  appear in the room when searched; bare `search` searches the room and
  everything in it).
- Exits are not listed in room descriptions by default (`salient =
  false`; the room text mentions them).  The `exits` command (also
  `list/show/examine exits`) lists them, with closed or locked doors
  noted; an exit with `obvious = false` (a secret door) is left out.  Walking through a closed,
  unlocked exit calls `openDoor` first (`autoOpen = false` to stop that).
- `Exit.connect(room1, dir, room2)` makes a pair of doors (twins, kept
  open/locked alike).  `Exit.oneWay(room, dir, dest)` makes a plain path
  (`closeable = false`: nothing to open or close).  An exit with no
  `dest` just prints its `failureMsg` (the hotel's "no vacancy").
- Scenery the room text mentions (the rat, the shackles) should still
  be an object, with `salient = false`, so the player can refer to it.
  A listed thing you can't take (the -R-Us shelves) sets `fixed = true`
  so "get all" skips it.
- In the game, `makeScenery` makes a piece of scenery, and `nameExit room,
  dir, names, desc` gives a visible place you can walk to ("tavern") as
  extra names for its exit, so EXAMINE and ENTER both work.  Most are in
  the "More scenery" section of `game.ms`; `tests/scenery.cmds`
  and `tests/wilds.cmds` try them.
- `tests/phrases.cmds` and `phrases2.cmds` to `phrases6.cmds` collect
  wordings that playtesters tried; add new ones there.
- `Place.lastResort` (`game.ms`) answers, by the noun, commands nothing
  else handled: CLIMB a mountain or tree, READ a sign or book, SEARCH the
  ground or the room by name.  `bodyCommand`, `knockCommand` and
  `scareCommand` are nearby, and so is `oddCommand` (LISTEN, SIT and STAND
  ON, CLOSE EYES, PICK LOCK, CUT, POUR, CATCH, LEAN and SUPPORT, HEAT,
  LIGHT, RAISE and LOWER, THROW X AT Y).
- `Character`: a person.  Not listed in "all"; first sight shows `desc`
  (or `introDesc`), then "X is here."  Hooks: `talk` ("talk to X", and
  `hear` calls it on "hello" or its name), `contain` (given something),
  `sell`/`buy`/`noStock` (a thing it buys goes into its contents,
with no price, so it won't sell it back), and messages `saleMsg`, `cantAffordMsg`,
  `refuseMsg`.  Its contents are its stock: a thing with a `price` is
  for sale (`buy X [from Y]`); a thing with a `value` sells to a
  character with `buys = true` (`sell X [to Y]`).  `following = true`
  plus `addDaemon` makes it follow the player (`canFollow(exit)`,
  `followMsg`); `walkTo(room, leaveMsg, arriveMsg)` moves it, telling
  the player what they see.
- Conversation: `char.addSpeech(topics, responses)`; topics is a word
  or phrase or a list of them, responses a string, a list (said in
  turn, cycling; topics added together share it), or a no-argument
  function returning the string.  `ask X about Y` (or `ask about Y`
  with one character here) calls `respondTo(topic)`: exact topic, else
  the longest known topic found in Y as whole words, else `dontKnow`.
  `say ...` (`Player.converse`): if it names characters here, only they
  may answer, else anyone; the first with a topic in it answers it;
  failing that, the ones named (all, for "hello") get `talk(said)`.
  Then everything else in the room `hear`s it.  `talk` takes an
  optional `said` (null for "talk to X").  `plainWords(s)` normalizes
  text for matching (lowercase, no punctuation or articles).
- Orders: `tell X to Y`, `ask X to Y`, "X, Y" and "X Y" call
  `X.order(Y)`; by default it answers a topic it knows in Y, or "pays
  no attention".  (`tell X about Y` is `ask`.)  A bare name asks "What
  do you want to tell X?"
- `ask X for Y` buys Y if X sells it, else asks about it.  `show X to Y`
  calls `Y.showTo(X)` (default: offer to buy it, or answer a topic that
  names it).  `ask X about me` (or any of `playerTopics`) uses
  `X.aboutPlayer`; in the game that's `strings.NAMEAboutYou` and
  `NAMEAboutYouAlive`, else `somebodyAboutYou`.  Topics also match with a
  plural "s" added or dropped.
- `trade X for Y` calls `who.barter(X, Y)`; in the game, shopkeepers answer
  with `strings.NAMEBarter`, and anybody else takes it as GIVE.
- `room.commandFailed(cmd)` is called when nothing understood cmd (which
  takes no turn, so no daemon runs).
- `Character.shopkeeper = true`: "ask X for Y" is always about X's stock.
  In the game, `shrugs` (in the `townsfolk` map) are a person's lines for
  topics they don't know.  Taking a thing whose price is 0 just buys it.
- `thing.refusal` (a string) is what you're told if you try to take, or ask
  for, a thing a character holds and doesn't sell (Gnolan's staff, Cliff's
  polearm).  `who.askedFor(wanted)` is the hook behind ASK X FOR Y: return
  true if it answered; otherwise it's about stock, or ASK ABOUT.
- `obj.lookBehind` is LOOK BEHIND X.  `bothWords` handles "take both glasses"
  for a single thing with `plural = true`.
- An override on `Character` itself can't call `super` (it would skip the
  library's version, which it replaced); copy what you need.
- `reword(cmd)` turns other ways of saying a command into the usual one
  before anything handles it (GREET X, ORDER X, HAND/PAY/DONATE X TO Y,
  GIVE BOB X, LIFT X, JUMP SOUTHEAST), so handlers needn't know them.  Speech verbs (SAY, SHOUT,
  YELL...) keep their commas, articles and "it".
- `exit`/`leave`/`get out` take the only obvious exit, or ask "Which way?".
  `follow X` goes after someone who has just left by `walkTo`
  (`state.departed`).
- Blindness: a game overrides `Player.canSee`; while it's false,
  `look` prints only `Player.blindMsg`, and `Player.blindRefusal(cmd)`
  turns away looking and walking (still taking a turn).  `flee` (or
  `run away`) goes out a random obvious, unlocked exit, blind or not.
- Moving: a game overrides `Player.canPass(exit)` (say why not and
  return false) and `Player.travelMsg(exit)` (text printed as you go,
  or null); `Exit.invoke` calls both.  The game uses them for the
  heavy rocks (`Exit.steepMsg`, `Player.heavyLoad`).
- `plural = true` on a thing with a plural name ("shot glasses") makes
  container messages say "contain" and "are"; `obj.verbS("contain")`.
- `Money` is a countable pile (the game names it "gold piece"); it also
  answers to a bare number ("give 2 to X").  `Player.cash`, `pay n`,
  `receive n`; `moneyPhrase(n)` reads "a gold piece", "12 gold pieces".
- Score: `awardPoints(points, forWhat)` adds to `state.score`, remembers
  the award for the `score` command ("Most recently, you got 5 points
  for finding Nilrem."), and prints "[Your score just went up by 5
  points.]".  It doesn't stop repeats; in the game, `scoring.awardOnce
  key, points, forWhat` does.  `state.maxScore` (400 here) is optional.
- `state.commandCounts` counts the commands the player has used, by verb as
  typed (`timesUsed("help")`); RESTORE and RESTART leave it alone.  `helpTip`
  uses it: a player who has never used HELP, and has gone more than
  `helpTipTurns` (30) turns without scoring, gets a tip to try it, again
  every 31 turns (`tests/helptip.cmds`).
- Goals: `goals` (or `goal`) takes no time and calls
  `Player.showGoals`, which a game overrides.  In the game, a step
  shows only once a character has told you about it
  (`goals.learn "brain"` where they say it), never from state you
  haven't discovered; it says what to do, not how.  After the false
  ending (`goals.alive`) it only says "What more could you want?"
  `goals.stuck` adds a "missed your chance" line when the game can no
  longer be won; update it when you add a trap.  `goals.ingredients`
  pairs each line of the note with its object, once that exists.
- Wearing: `wearable = true` lets the player `wear`/`put on` a thing
  (`remove`/`take off`); `worn` says whether it's on, and it comes off
  when it leaves the player.  Hooks: `wear`, `takeOff`.
- Death: `die(msg)` prints msg and ends the turn (no more daemons tick);
  the main loop then prints `state.deathBanner` and
  `state.deathSummary` and asks: restore the last save, restart, or
  quit.
- Winning: `win` ends the game without the death messages (print your own
  ending and score first); then the same question as after a death.
- Scenes: `room.intercept(cmd)` is offered every command (but the meta
  ones, like SAVE) before anything else; return true if handled.  Set
  `state.dropRest = true` to ignore the rest of the input line.
- Saving: `save [NAME]`, `restore [NAME]` (or `load`), `restart`; these
  take no turn.  `playGame(@intro)` snapshots the whole game (every map
  reachable from the globals, numbered in a fixed order) before
  starting; a save file lists the maps that changed since, plus maps
  made during play, and restoring rewrites every numbered map in place.
  Restart = restore with nothing changed (then intro and look again).
  Functions aren't saved, so don't assign new functions during play;
  run-specific state keys (`logPath`, ...) go in `saveLoad.ignoreKeys`.  Any change to the game's objects invalidates old
  saves (the signature check says so).  Saves go in `saves/`
  (git-ignored; `setSaveDir`, or `TA_SAVEDIR`); play.sh gives each run
  an empty folder, so a replay never sees saves from a later turn.
  Globals that were there before `saveLoad` was imported (Mini Micro's
  `/sys/startup.ms` makes some) are left out, unless the game replaces them
  before `playGame`; globals starting with `_` are too.  So import `textAdventure` before making any globals.
  Maps frozen at the start are only numbered, never written to.
  All this is in `saveLoad.ms` (`takeSnapshot`, `save`, `load`, `revert`,
  `exists`, `latest`).  With no folder (`setSaveDir null`, `TA_SAVEDIR=0`),
  or one it can't write to, saves stay in memory until the program ends,
  and SAVE says so.  A `# saves: memory` line in a `.cmds` file tests that
  (`tests/memsave.cmds`).
- Print messages with `printWrap` (wraps to 67 columns, the width of Mini Micro, and honors
  `state.prefix`), not `print`.  Use `pause` instead of `wait`.
- `descInRoom` must return a string (or null), not print.
- `loadStrings(path)` reads a strings file: `key: text`, wrapped over
  any number of lines, ending at a blank line; `#` comments between
  entries.  Lines are joined with one space, or two after . ! ? (so
  never end a line with an abbreviation).  Returns a map, so a typo'd
  key is an error.

## The Mini Micro UI

- Mini Micro is the real target; the command line is for testing.
- `game.ms` replaces the library's `playGame` with its own, which calls
  `updateUI` before each prompt (so once per line typed).  Keep the rest
  of the loop in step with the library's, which `gargoyle.ms` still uses.
- `ui.setStatus` and `ui.setSound` hold whatever can be decided without
  Mini Micro; only the methods of `miniMicro` touch the screen or sound.
  Anything added there needs a `mock` version too, that `report`s it.
- `TA_UI=1` makes the mock print what it's told, in brackets.  A
  `# ui: show` line in a `.cmds` file does that (`tests/statusbar.cmds`).
- Text colors: the library calls `setStyle` with "main", "room", "aside" or
  "input", which does nothing there; `game.ms` replaces it with
  `ui.setStyle`, and `ui.textColors` has the colors.  Print the system's
  own messages (scores, saves, "(with the key)") with `printAside`, and
  read input with `inputLine`.  A `# ui: styles` line in a `.cmds` file
  marks each change, like `<room>` (`tests/styles.cmds`).
- `room.ambience` is the background sound there: a file in
  `oak-ms/sounds/`, or null.  A missing file is just silence.
- Don't make globals with the names of Mini Micro's own.  In Mini Micro 2,
  much of what used to be intrinsic (`display`, `key`, `text`...) is now
  globals made by `/sys/startup.ms`, so ours would replace the real ones,
  and break the prompt even after the game: a global called `display` broke
  `clear`.  So it's `skeletonKey`, `displayPart`, `bathroomWindow`,
  `townWelcome`, and `playGame` (not `run`).  To check, enter `print saveLoad.replacedGlobals`
  in Mini Micro after quitting the game; it should print `[]`.
- To add a display, change a layer's mode:
  `display(2).setMode displayMode.text`, then use `display(2)`.
- Run `ui.ms` by itself (in either host) for a sample status bar.

## Writing game text

- Put any text longer than a line in `oak-ms/strings.txt` and use it as
  `strings.someKey` (keys: `roomDesc`, `thingDesc`, `thingInRoom`,
  `thingNoGet`, or a short name for a message).  Short one-liners
  (exit descriptions, brief replies) can stay in `game.ms`.
- Text about the gate guard says "Cliff"; print it with `guard.named(s)`,
  which makes it "the guard" until the player knows his name.
- Quote speech (and signs, labels, etc.) with double quotes, never
  single.  In strings.txt just type `"`; in a MiniScript literal,
  double it: `"Bob says, ""Hi."""`.
- Text that varies gets one entry per variant (`hansDescChained`,
  `hansDescFree`), chosen in code.
- Keep new text consistent with the design doc's Backstory and The
  ending sections: the old Baron, his daughter (the Baroness Constance,
  asleep behind the steel door), the castle empty for 30 years as far
  as the town knows, Cliff the gate guard.  The townspeople believe the
  palace is real and the wizard lives in it.  The knight is Sir Ossian
  and his horse was Biscuit, but the game never names the knight until
  Cliff's quiz in Act 4.

## MiniScript notes

- Command-line MiniScript 2.0 at `/usr/local/bin/miniscript`.
  `import "name"` finds modules beside the script and standard ones
  (e.g. `import "mapUtil"` adds `map.get(key, default)`; plain maps have
  no `.get`).
- In a module, `globals` is the main program's globals; module-level
  names are reachable from its functions via `outer`.
- Calling a method through a function reference does not bind `self`:
  `f = @Player.get; f self, item` fails.  Call methods with dot syntax.
- `input` returns null at end of input; the main loop exits cleanly.
- Strings have no `.trim` unless you `import "stringUtil"` (the library
  does).
- A string can't span lines.  For a long docstring, end each line with
  `+`:  `"Turn on the log.  The TA_LOG " +` / `"variable overrides it."`
- Imports: `import "importUtil"`, then `ensureImport "mapUtil"` (or a list
  of names), which imports each module once, at the global level.
- `env.MS_SCRIPT_DIR` may be relative (`.`), and `file.parent(".")` is
  `.`; use `file.child(env.MS_SCRIPT_DIR, "../x")` to reach the parent.
- An error value (what `file.makedir` and such return on failure) stops the
  program if nothing keeps it: write `result = file.makedir(path)`, not a
  bare call, where failing is all right.
- Mini Micro (`oak-ms` mounted as `/usr`): check for it with
  `version.hostName == "Mini Micro"`.  It has no `env.MS_SCRIPT_DIR`,
  but `_sourceFile` (which command-line MiniScript lacks) gives this
  script's path, and nothing outside the mounted disk can be reached.
  `game.ms` works out `gameDir` either way; there, it keeps no playtest log,
  and saves go in `/usr/saves` or in memory.

## Status and next steps

Done: library cleanup and parser; the whole map (rooms and plain paths;
`tests/map.cmds` walks it); locked doors and keys;
containers; countables; lighting; daemons; tests; searching and hidden
things; USE X ON Y; auto-opening doors; Hans (free, talk, follow).
Characters and money; the town (`tests/town.cmds`): selling the brooch,
buying, the -R-Us store's rotation, the bartender, Nilrem's walk to the
palace and his chant, which calms the gale at 21 for one turn, Ron, Ian,
the proprietor, the evangelist's hints, and Buff.  Score, with the
original's awards so far: Hans out of the castle (5), the gate (15),
the wizard (8, once, fixing the original's repeat), the brain (12),
the gnome guards (10), your flesh (25), the elixir (15).  Wearing; the gate
guard (wear the robe and gauntlets, or the ship's suit, or die); death; save, restore and
restart (`tests/saving.cmds`).  Conversation: `ask` and topics in
`say` (`tests/talk.cmds`); the guard and the bartender have topics
(the bartender's gossip about the wizard is the first goal clue).
The wizard (`tests/wizard.cmds`): lays out the plan a step at a time
(brain, then Gnolan, then skin), takes the brain (12 points), and
answers topics.  Nilrem's round trip: ten turns at the wizard's, then
back to the tavern, and he sets out again next time you're there.  He goes
away with the wizard only once you've heard the chant
(`nilrem.chantHeard`, `tests/nilrem.cmds`); until then he keeps walking,
as you can cross the gale by carrying a rock and never learn it.
The gnomes (`tests/gnomes.cmds`): the guards take the Veg-O-Matic and
let you by for two turns (miss that, or go before the wizard sends you,
and telling them he sent you gets you in: `captain.vouched`,
`tests/gnomes2.cmds`); Gnolan, told the wizard sent you, sends you
for a brain if you have none (`gnolan.expecting`: the guards then let you
back in), and regrows your flesh (the wizard then vanishes, usually with Nilrem, and the note appears);
the skin fits only after that; the gate guard reacts to flesh.  The
map and town tests start by fetching the disguise.  The spike pit
(`tests/pit.cmds`): PRAY there and Mercury heals you, gives you the
healing elixir (the first ingredient on the note's checklist) and
opens the jungle path (55); DIAGNOSE.  Keep it hard: the only hint in the
pit is one remark about the evangelist, if you've met him and thrash about
(`pit.nudge`; `tests/clues.cmds`, `tests/clues2.cmds`).  Orders and the serpent
(`tests/serpent.cmds`): "Hans, wait" and "Hans, follow me" (also
TELL/ASK HANS TO ..., or saying "wait" near him); the serpent spits
into the shot glasses held over your eyes (COVER EYES WITH GLASSES or
WEAR GLASSES) for the Poison Saliva (14), and blinds, then bites, if
you come without them or linger (FLEE saves you); covering your eyes
with the robe or gauntlets leaves you blind (`Player.eyeCover`); the
suit's visor saves your eyes but wastes the saliva (`serpentVisor`); the hissing and the blinded monkey on
the narrow path (27) warn you.  The map test wears the glasses there.
Ugo and the bed rock (`tests/ugo.cmds`): he trades a rock for the
toothbrush (SAY, ASK FOR or GET it; give back a wrong one to pick
again), 10 points for the bed rock; you lug a rock (one at a time),
can't take it up 40 U, 36 U or the fire escape, and the gale can't
blow you back while you carry it.  The tribe and the transporter
(`tests/tribe.cmds`): "E = mc^2" sets the tribe arguing (10), so you
can take the ornament, the communicator (too soon is fatal; stay too
long and they adopt you); open it and say "beam me up" (12); Scotty
in the transporter room (53) beams you back (the platform, N) or to
the Mountain Top (5); the locker's suit and box; no beaming from
`underground` rooms or with a rock.  Hans stays where you left him.
The volcano and the snowman (`tests/ember.cmds`): walk into the gale
(21) with the open umbrella, or open it there, and fly to the volcano
(10; fatal without the suit; not with a rock; Hans stays behind); the
ember (`heat` daemon: held bare it burns a carried `burns` thing now
and then (never the robe or gauntlets), or kills you without the suit; so does losing the suit in
the volcano or magma); the box carries it, but not with anything that
burns; out through the magma to the fissure (42).  On the Mountain
Top, give the charm to the snowman for the Heart of Ice (15), which
never melts.  `CHEAT [N]` gives N gold pieces (default 20) for
testing; `cheatsEnabled = false`
in `game.ms` turns it off.
The West Wind (`tests/wind.cmds`): hook the bottle out of the grid at
the Edge of World with the umbrella; uncork it and take out the
message stuck in its neck; uncorked in the gale (21) it fills, and
corked it keeps the West Wind (12), a thing inside the bottle; left
open elsewhere, the wind escapes.
The Navel Lint (`tests/lint.cmds`): 33 E drops you into the persontrap
(34); Hans, if following, stays at the rim.  Search for the vine;
THROW VINE (or LASSO ROOT) catches the root on the tenth try, from a
fixed list (`vineMiss1`..`9`), or THROW VINE TO HANS at once (8);
whatever you left below comes up too, and you never fall in again.
PUT VINE ACROSS SLOWSAND opens 33 S (7).  From the tree (37), drop the
sandwich through the hole: the dragon sleeps belly up (`dragon.coma`);
meet it awake and it eats you.  JUMP into the den and GET LINT (15).
Desire (`tests/desire.cmds`): chat with Cliff and he sets his empty
flask on the gatepost; shout about a skeleton (`guard.isAlarm`) or
"Hans, talk to the guard", and take it while he looks away.  In the
hotel room (16, by the fire escape) the scene runs as the original's
(`hotelRoom.step`): HIDE the turn after you arrive, or the couple kill
you, and stay hidden until they snore; catch the Desire in the flask
(14).  All eight ingredients are now in.
The resurrection (`tests/resurrection.cmds`, the whole game so far,
dungeon to false ending): with all eight in the Wizard's Shack (on the
floor or carried; `inShack`), the wizard comes home from fission
(`resurrection` daemon); SHOW NOTE TO WIZARD and he brews them (30;
the ember's arrival there is 10), `goals.alive`, and the false ending.
Then each townsperson welcomes you once (`townWelcome` daemon), your
first beer is free (`bartender.sell`), and Cliff no longer needs the
disguise.
Cliff's quiz (the end of `tests/resurrection.cmds`): the clues are the
brooch's worn inscription (whoever bought it keeps it, and shows it
again if asked; it answers the first and third questions), and the
statuette, which names Biscuit once you're alive.  Once alive,
anything said to Cliff (TALK, SAY, ASK, orders, ANSWER) starts the
quiz, or resumes it at the question you missed (`guard.wantsQuiz`);
while he waits, anything said to him is the answer, bare ones too.  Passing gives the steel key (50), which
unlocks the steel door between the Guard Room and the Castle Hall.
The bathroom mirror shows what you are; EXAMINE ME (`Player.desc`) does
too, if a thing with `showsPlayer` is in the room, and otherwise says what
you see by looking down.  The inner castle (the end of
the same test): Cliff blocks the castle gate (`castleGateway`) until
you pass; the Castle Courtyard (56), the Castle Hall (57), the
Mechanical Room (58), whose controls are red herrings (`contraption`:
a fish on the display, then red, then the narrator says so) around a
vault door only Hans can open (`vault`: he reads the German plate the
turn he arrives, and knocks it open once you say almost anything to him
about it, see `vault.isAsked`), and the Sleep Chamber
(59), where the Baroness sleeps (the kiss joke) under a headboard
carved with her answer to the verse on the dungeon wall.  The ending
(`ending`; same test, four ways from one save): saying the promise there
("once a knight, forever your knight", or RECITE VERSE once you've read
the wall) wakes her, and `sleepChamber.intercept` runs the scene, a step
a turn (brooch, Biscuit, what it means, close).  A word in
`ending.topics` gets its answer instead (once each); anything else plays
the next step; leaving goes to the close.  50 points, and `win`.
Working at McSlop (`tests/cooking.cmds`, `cooking2.cmds`): ask Buff about
a job, or offer to help (`buff.offeredHelp`), and `buff.offerJob` asks "Play
the cooking minigame [Y/N]?" (`ui.askYesNo`: a single key in Mini Micro, a
line of input on the command line), runs it (`ui.playCooking`) and pays you.
On the command line it says it needs Mini Micro, unless `TA_COOKING_PAY`
(a `# cooking: N` line in a `.cmds` file) gives the pay to pretend it earned.
There's no limit yet on how often you can play.

Next: the rest of the design doc's "Missing clues" checklist, mostly
as topics for the characters (`addSpeech`); the rest of the
townspeople need topics too; the open items in `playtest.md`;
asking "which do you mean?" for ambiguous non-door names; then the rest
of the game, per the design doc: puzzles, characters and things, region
by region.

Map notes: `game.ms` wires the exits exactly as `ROOM.INFO` has them
(checked mechanically), except the gnome shaft's (45 E is guarded;
see `shaftWay`; 29 SE, into the spike pit, leads to 55 once Mercury
has been, see `pitWay`; the transporter platform, 53 N, beams you
back down, see `platform`; 33 E into the persontrap, see `trapWay`,
which has no way out but the vine, and 33 S, see `bridgeWay`, which
the vine opens).  The volcano (47) is reached only by the umbrella
flight (see `umbrellaFlight`).  The inner castle (56-59, through
Cliff's gate, 6 S) is new, not in `ROOM.INFO`.  Room numbers are in
comments in `game.ms` and `strings.txt`.

Content fixes so far: the shack said "To the west is the castle"; the
castle is east, so it now says east.  The Dead End's "As you plunder
into this tiny clearing" now says "blunder".
