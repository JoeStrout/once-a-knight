# Once a Knight

_My deepest foray into Infocom-style interactive fiction -- finally being finished, in MiniScript_

You wake in a castle dungeon to the sound of dripping water.  You were once a knight, but now you are a mere skeleton.  Can you restore yourself to life and resume your honored place among the defenders of the kingdom?

## History

This was an advanced Applesoft BASIC project to create a work of interactive fiction, driven by puzzles, story, and humor in the style of the great Infocom adventures.  I wrote this in the mid-1980s on an Apple //e home computer.  By this point I believe I had played quite a few: Zork, Hitchhiker's Guide to the Galaxy, and Leather Goddesses of Phobos stand out in my mind.  I loved these games, and respected the quality of their code; they created detailed, simulated worlds in which the player was free to do almost anything, and also had an amazingly advanced understanding of natural English commands.

I believe I had already created the SHIRE adventures by this point, which was inspired by an earlier open-source project called EAMON.  That used simple VERB-OBJECT style commands, but I was eager to try creating a real sentence parser, and also to make a much deeper game.  I succeeded on both counts; Once A Knight's parser was even more advanced than Infocom's, and the game was certainly deeper and more sophisticated than any I'd made before.

I tried to get Infocom themselves interested in the game.  I sent them a proposal packet with detailed game-design documents, including a walk-through outlining all the puzzles, sample descriptions, and more.  They sent me a polite rejection letter.  So I resolved to continue work on it myself.

I poured lots of time into programming this game, and writing all the descriptions and other text that go into it.  Good progress was made.  I was in high school at this point -- perhaps a sophomore?  Alas, demands of school and real life, and my general tendency to get distracted by the next great idea, kept me from ever actually finishing this game.  It worked as far as it went, though, and I like to think it was fun to play.  In 2010 I started to convert it to REALbasic, so as to finally finish it, but again failed to follow through.  Now and then I think about trying again -- and it's pretty much the _only_ project so old that tempts me so.  Maybe someday!

## Someday is now

This repository is that attempt.  The game is being rebuilt in [MiniScript](https://miniscript.org), keeping the original story, puzzles, and prose, on top of a small, general-purpose text adventure library.  The original Applesoft code never got as far as the ending; that part will be new.

**Status:** early.  The library and parser are in place.  You can walk the whole map, but so far only the castle where you wake up has its things and puzzles.

## Playing

You'll need [command-line MiniScript](https://miniscript.org/cmdline/).  Then:

```
cd oak-ms
miniscript game.ms
```

Type commands in plain English: `look`, `get key`, `put key and toothbrush in pockets`, `unlock the door with the key, then go north`.  Type `help` for more.

## What's here

| Path | What it is |
| --- | --- |
| `oak-ms/game.ms` | The game |
| `oak-ms/strings.txt` | The game's descriptions and other long text |
| `oak-ms/textAdventure.ms` | The text adventure library: world model and sentence parser |
| `oak-ms/saveLoad.ms` | Saves and restores the whole game, on disk or in memory |
| `oak-ms/ui.ms` | Mini Micro's status bar and background sounds, with a mock for the command line |
| `oak-ms/gargoyle.ms` | *The Greedy Gargoyle*, a five-minute demo puzzle built on the same library |
| `play.sh` | Plays a game one turn at a time from the shell, by replaying a saved session (handy for automated testing) |
| `ai_play.py` | Has an OpenAI model playtest the game and write a review (needs an API key) |
| `run_tests.sh`, `tests/` | Walkthrough tests: replay a list of commands and compare the transcript with the expected one |
| `reference/Applesoft-source/` | The original 1980s Apple II source and data files |
| `reference/ConvertedData/` | The original room, object, and character descriptions as plain text |
| `reference/Once a Knight — Design Doc.md` | Map, characters, objects, and puzzles.  **Contains major spoliers!** |

## Testing

```
./run_tests.sh
```

Each file in `tests/*.cmds` is a walkthrough.  The script replays it and reports any difference from the saved transcript in `tests/*.expected`.
