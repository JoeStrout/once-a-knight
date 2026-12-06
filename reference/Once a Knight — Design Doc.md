# Once a Knight — Design Doc

Dec 6, 2026 · @Joe Strout

## Overview

Once a Knight is a comic text adventure in the Infocom style. A knight wakes after 50 years in a castle dungeon as an undead skeleton, and must rebuild himself step by step back into a living man. The score runs to 400 points; the code awards about 126 so far.

The tone is wry and self-aware. The narrator jokes with the player, the gods are petty, and puzzles lean on anachronism (E = mc², a Star Trek communicator, a "-R-Us" chain store) and wordplay (Nilrem is Merlin backwards).

**State of the original.** Written in Applesoft BASIC on an Apple II with an 80-column card. It is playable from the dungeon through the brain, flesh and skin steps and much of the ingredient hunt, but the resurrection ending and several areas are unwritten. Source lives in `~/DailyPurge/OnceAKnight/source`:

| File | What it is |
| --- | --- |
| `PARSER9.TXT` | Main game program, listed as text (the latest version) |
| `PARSER.8`, `PARSER.9` | The same program, tokenized Applesoft (8 is an older version) |
| `FILEEDIT3.TXT`, `FILE.EDIT.3` | Authoring tool for editing descriptions and the info files |
| `ROOM.INFO`, `OBJ.INFO`, `CHAR.INFO` | Sequential text tables of rooms + exits, objects, characters |
| `ROOM.DESC`, `OBJ.DESC`, `CHAR.DESC`, `EFFECTS` | Random-access text files (207-byte records) holding all prose |
| `XTR.VRBLS` | Beagle Bros' Extra Variables utility (1985), not game code |
| `HELLO`, `SPEEDOS` | Disk boot program and a DOS speed-up |

## Story and progression

The knight's path runs skeleton, then zombie, then living man. The first eight steps are a single chain and all are coded. The note then asks for eight ingredients that can be gathered in any order; four are coded.

&#91;embedded content: main quest · 8 steps, 8 ingredients, 1 ending\]

The note allows substitutions: the fiery ember stands in for "Flame 560 deg.", since the store's flame is only guaranteed past 200 degrees. Gathering the ember needs its own chain: the communicator, then the ship's suit and box, then the umbrella flight to the volcano.

## Map

The world has 55 rooms in seven regions, all decoded from `ROOM.INFO`. The castle sits at the centre: the town runs north of it, the grasslands and palace west of town, the forest and jungle south-west, the hills and mountains east, and a spaceship in orbit is reached only by transporter.

Exit notation: a negative exit is a secret door found by `LOOK`; 100–199 is a locked door; 200+ prints an EFFECTS message instead of moving you.

| # | Room | Exits | Notes |
| --- | --- | --- | --- |
| **Castle** |  |  |  |
| 1 | Dungeon | N (locked), W (secret grate) | Start. Hans chained here; broach hidden in the filth |
| 4 | Guard Room | S 1, W 5 | Gauntlets, sandwich |
| 5 | Bathroom | E 4, W 2 | Window is missing: the way out |
| 2 | West of Castle | N 6, E 1, S 23, W 3, NE 6, SW 23 | Grate back into the dungeon (too small for Hans) |
| 3 | Run-Down Shack | E 2, S 23 | Key, toothbrush, robe |
| 6 | Castle Gate | N 8, E 39, W 2, NE 41, SW 2, NW 19 | Guard kills a visible skeleton |
| **Town** |  |  |  |
| 8 | South End of Town | N 10, E 9, S 6, W 7, SW 2 |  |
| 7 | Tavern | E 8 | Bartender, Nilrem; beer, shot glasses |
| 9 | Ron Company | W 8 | Gadget shop: Veg-O-Matic |
| 10 | In Town | N 13, E 11, S 8, W 18 |  |
| 11 | Umbrella Shop | W 10 | Ian; umbrella |
| 13 | In Town (uptown) | N 15, E 14, S 10, W 12 | Evangelist |
| 12 | Charmz-R-Us | E 13 | Name and stock rotate each time you leave |
| 14 | McSlop | W 13 | Buff the counter girl |
| 15 | North End of Town | N 17, E → "no vacancy", S 13 | Hotel front door |
| 16 | Happy Hotel (room) | E 44, W 15 | Entered by the fire escape from 44 |
| 17 | Edge of World | S 15 | Unfinished edge of creation, blue grid below |
| **Grasslands** |  |  |  |
| 18 | Grasslands Near Town | E 10, W 19 |  |
| 19, 20 | Grasslands | E/W chain | Wind builds |
| 21 | Grasslands Near Palace | E 20, W 22 | Gale blows you back unless calmed |
| 22 | Wizard's Shack | E 21 | The "palace" is an illusion; wizard |
| **Forest and jungle** |  |  |  |
| 23 | Edge of Forest | N 3, S 24, NE 2 |  |
| 24 | Forest Path | N 23, SE 25 |  |
| 25 | Fork in Path | E 29, S 26, NW 24 |  |
| 26, 27 | Jungle Path | 26: N 25, SW 27 · 27: NE 26, NW 28 |  |
| 28 | Dead End | SE 27 | Serpent |
| 29 | Forest Path | W 25, SE 30 |  |
| 30 | In the Pit | none | Spike trap; only prayer gets you out |
| 55 | Jungle Path | E 31, NW 29 | Opened by Mercury after the pit |
| 31 | Another Fork | E 32, W 55, SE 33 | Drums to the east |
| 32 | Tribal Village | W 31 | Chief, warriors, tribespeople; equation tree, ornament |
| 33 | Jungle Path | E 34, NW 31 | Slowsand pit to the south |
| 34 | Persontrap | none | Vine hidden here |
| 35 | Jungle Path | N 33, W 36 | Slowsand bridged by the vine |
| 36 | Base of Tree Cave | N 38, E 35, U 37 |  |
| 37 | In the Tree | D 36 | Hole into the dragon's den |
| 38 | Dragon's Den | S 36 | Green dragon |
| **Hills and mountains** |  |  |  |
| 39 | Foothills | E 40, W 6, NE 41 |  |
| 40 | Hills | W 39, U 45 |  |
| 41 | Hills | N 42, SW 39 |  |
| 42 | Hills | S 41, NE 43 | Steaming fissure |
| 43 | Base of a Cliff | N 54, W 44, SW 42 |  |
| 44 | Hills | E 43, W 16 | Fire escape to the hotel |
| 54 | Cave | S 43 | Caveman |
| 45 | Cave Entrance | E 46, D 40 | Gnome guards and their captain |
| 46 | Gnome Shaft | W 45 | Gnolan |
| 47 | Volcano | D 48 | Umbrella flight lands here; ember |
| 48 | In the Magma | W 49, U 47 | Needs the suit |
| 49 | Still in the Magma | E 48, W 42 |  |
| 50 | Mountain Top | D 41 | Ice slide; no way in yet |
| **Spaceship** |  |  |  |
| 53 | Transporter Room | N back to where you beamed from, W 52 |  |
| 52 | Corridor | E 53, W 51 | Security alert |
| 51 | Locker | E 52 | Environment suit, metal box |

## Characters

There are 22 characters. Hostile ones (the serpent and the dragon) are flagged in `CHAR.INFO`; the rest are neutral. Six will buy items from you: the bartender, Ian, the proprietor, the wizard, the gnome captain and Gnolan.

| # | Name | Where | Role |
| --- | --- | --- | --- |
| 1 | Hans | Dungeon (chained) | Fellow prisoner in jail for a speeding ticket; German-accented comic sidekick who follows you once freed |
| 2 | Bartender | Tavern | Buys items |
| 3 | Guard | Castle Gate | Kills you if he sees bone (wear robe and gauntlets) |
| 4 | Nilrem | Tavern | Young show-off magician; walks to the palace and speaks the wind-calming chant |
| 5 | Ron | Ron Company | Sells the Veg-O-Matic |
| 6 | Ian | Umbrella Shop | Sells the umbrella |
| 7 | Proprietor | -R-Us store | Sells whichever item the store currently stocks |
| 8 | Evangelist | In Town (13) | Begs coins for Zeus; paying him buys prayer hints |
| 9 | Buff | McSlop | Counter girl; no role yet |
| 10, 11 | Man, Woman | Happy Hotel | The couple; the source of Desire |
| 12 | Wizard | Wizard's Shack | Absent-minded, demon on his beard; installs your new brain, sends you to Gnolan |
| 13 | Sserpent | Dead End | Spits blinding venom; the source of Poison Saliva |
| 14 | Mercury | Appears on prayer | Messenger god; heals you once, gives the elixir |
| 15 | Chief | Tribal Village | Speaks in equations |
| 16 | Warriors | Tribal Village | Chant "Y = mx + b"; kill you if you take the ornament too soon |
| 17 | Tribespeople | Tribal Village | Argue over your E = mc² answer |
| 18 | Dragon | Dragon's Den | Green dragon; the source of Navel Lint |
| 19 | Captain | Cave Entrance | Gnome guard captain |
| 20 | Gnome | Cave Entrance | Second gnome guard |
| 21 | Gnolan | Gnome Shaft | Gnome inventor who regrows your flesh |
| 22 | Caveman | Cave (54) | "Ugo buga"; no role yet |

## Objects

There are 26 objects. Prices are in gold pieces (G.P.); the broach is the main source of money (sell it for 45). Several objects start nowhere (location 0) and appear when a puzzle is solved.

| # | Object | Starts | Price | Use |
| --- | --- | --- | --- | --- |
| 1 | Broach | Dungeon, hidden | sells for 45 | Starting cash |
| 2 | Key | Shack |  | Unlocks the dungeon door and Hans' shackles |
| 3 | Toothbrush | Shack |  | None yet (joke item) |
| 4 | Robe | Shack |  | Hides your bones from the guard; raises carry limit from 5 to 10 |
| 5 | Hans | Dungeon |  | Chained prisoner; becomes character 1 when freed |
| 6 | Gauntlets | Guard Room |  | Hide your bony hands from the guard |
| 7 | Sandwich | Guard Room |  | None yet |
| 8 | Beer | Bartender | 1 | None yet |
| 9 | Glasses | Tavern |  | Two shot glasses: cover your eyes with them to catch the serpent's saliva |
| 10 | Veg-O-Matic | Ron | 15 | Bribe for the gnome guards |
| 11 | Umbrella | Ian | free | Open it in the gale to fly to the volcano |
| 12 | Charm | -R-Us store | 10 | Stock while the store is Charmz-R-Us |
| 13 | Brain | -R-Us store | 19 | Give to the wizard |
| 14 | Skin | -R-Us store | 9 | Wear after your flesh is regrown |
| 15 | Flame | -R-Us store | 7 | Too cool for the recipe; the ember substitutes |
| 16 | Note | appears in Wizard's Shack |  | Wizard's ingredient list for the resurrection |
| 17 | Elixer | from Mercury |  | Ingredient 1: Healing Elixir |
| 18 | Tree | Tribal Village |  | Covered in equations; "E = ?" unsolved |
| 19 | Ornament | Tribal Village |  | Turns into the communicator once taken |
| 20 | Communicator | from the ornament |  | Open it and say "Beam me up, Scotty" |
| 21 | Suit | Ship's locker |  | Environment suit: survive the flight, volcano and magma |
| 22 | Box | Ship's locker |  | Inch-thick metal box (capacity 7); carries the ember safely |
| 23 | Ember | Volcano |  | Ingredient 3, substituting for "Flame 560 deg." Burns you and your gear unless shielded |
| 24 | Saliva | from the serpent |  | Ingredient 7: Poison Saliva, caught in the glasses |
| 25 | Desire | from the hotel couple |  | Ingredient 6 |
| 26 | Vine | Persontrap, hidden |  | Bridges the slowsand to reach the tree cave and dragon |

Object types: 0 plain, 1 container, 2 wearable, 3 readable, 4 food, 5 substance, 6 key, 7 a person as object. A type of 10 or more means "sellable for that many G.P."

## Puzzles and scripted events

Ten scoring events are coded, worth 126 of the 400 points. Spoilers follow: each row gives the solution as the code implements it.

| Puzzle | Solution | Points | Code |
| --- | --- | --- | --- |
| Escape the dungeon | `LOOK` finds the secret grate west and the broach. Go west, take the key from the shack, return, `UNLOCK DOOR` |  | 6200, 9000 |
| Free Hans | `FREE HANS` with the key; he follows you but won't fit through the grate | 5 for bringing him to West of Castle | 10000, 4300 |
| Pass the gate guard | Wear the robe **and** the gauntlets, or he kills you on sight | 15 on first reaching the gate | 1610, 4610 |
| Money | Sell the broach to a buyer (bartender, Ian, proprietor, wizard, captain or Gnolan) |  | 11000 |
| Calm the wind | Visit the tavern while Nilrem is there; he walks to the palace and chants. At Grasslands Near Palace say `"FRIPPIN ON THE JIM JAM"` then `"FOOTEN ON THE WAZZA"`, then go west at once (it lasts about one turn) | 8 on reaching the wizard | 14110, 1660, 4650 |
| New brain | Buy the brain while the shop is Brainz-R-Us (leave and re-enter to rotate it), `GIVE BRAIN TO WIZARD` | 12 | 41000, 15110 |
| Get past the gnome guards | Buy the Veg-O-Matic from Ron, give it to a guard. They play with it for 2 turns | 10 on entering | 15130, 4410 |
| Regrow flesh | In the Gnome Shaft, say anything containing `WIZARD`. Take off the robe so Gnolan can study your bones; wait about 8 turns | 25 | 14130, 1780 |
| Skin | Buy the skin at Skinz-R-Us and wear it after your flesh is back: "zombie status". Then read the note left in the Wizard's Shack |  | 7120, 20000 |
| Prayer | Pray only when badly hurt: in the spike pit. Mercury heals you, gives the elixir and opens a path. Praying anywhere else uses up your one prayer | 15 | 18500 |
| Communicator | In the village say `"E = MC^2"`; while the tribe argues, take the ornament (it becomes the communicator) and leave within about 9 turns or be adopted for life |  | 14140, 2110, 1810 |
| Reach the ship | `OPEN COMMUNICATOR`, `SAY "BEAM ME UP SCOTTY"`. Take the suit and box from the locker; north on the platform beams you back | 12 on first beam-up | 14180, 4440 |
| Ride the wind | Wear the suit, open the umbrella, walk into the gale toward the palace: you are carried to the volcano. Without the suit you burn | 10 | 4630 |
| Ember | Carry it in the box. Held bare without the suit worn, it kills you; it burns your other items each turn |  | 1820 |
| Serpent's saliva | `COVER EYES WITH GLASSES` before entering the Dead End; the saliva lands in the glasses. Leave next turn or the serpent bites | 14 | 24000, 1840 |
| Desire | Enter the hotel room from the fire escape, `HIDE` under the bed before the couple arrives. Desire appears on the floor on turns 5–6 of the scene |  | 25000, 1850 |

Other scripted moments: the evangelist accosts you on your first visit uptown and gives two hints for coins; saying `HELLO` to Hans or the wizard has special replies; the hotel clerk turns you away at the front door.

## Engine design

The engine is a data-driven sentence parser over a small world model, with every line of prose kept on disk and loaded only when it is printed. Line numbers below refer to `PARSER9.TXT`.

### Parser (lines 200–1550)

1. **Normalise** (400): commas and periods become `AND`, extra spaces collapse. One input line can hold several commands: `GET KEY. GO WEST`.
2. **Classify words** (300): each word is looked up in the vocabulary, then the object names, then the character names.
3. **Parse a clause** (1040–1130): verb, then direct object, then an optional preposition and indirect object. If no preposition follows the object, it scans ahead for one later in the clause.
4. **Resolve** : `IT` means the last object mentioned; `G` or `AGAIN` repeats the last command; a missing object prompts (`GET WHAT?`, `GIVE BROACH TO WHOM?`).
5. **Dispatch** (1450): `ON V GOSUB` jumps to the verb's handler, numbered 2000–29000.
6. **Tick** (1600): advance every timed event, update score and turn count on the status line, then parse the rest of the line.

| Word type | Meaning | Words |
| --- | --- | --- |
| 1 | Verb (with verb number) | GET, DROP, GO + 14 directions, INVENTORY/I, LOOK/EXAMINE, WEAR/DON, REMOVE, UNLOCK, FREE, SELL, BRIEF/SUPERBRIEF/VERBOSE, BUY, SAY/CHANT, GIVE, SAVE, RESTORE, WAIT, PRAY, DIAGNOSE/STATUS, READ, OPEN, CLOSE, PUT/PLACE, COVER/UNCOVER, HIDE, THROW/CAST |
| 2 | Noun | ALL, DOOR, IT, EYES, plus every object and character name; any quoted string or number |
| 3 | Preposition | ON, IN, INTO, TO, AT, FROM, WITH |
| 4 | Conjunction | AND, THEN |
| 5 | Skipped | A, AN, THE, HER, MY, HIS |

### World model

| Array | Holds |
| --- | --- |
| `OL(o)` object location | room number; 101 carried; 102 worn; 200+n inside object n; 300+n held by character n (for sale); negative = hidden in that room until `LOOK`; 0 = nowhere |
| `OT(o)`, `OW(o)`, `OI(o)` | type, weight (over 30 cannot be taken), and an info value whose meaning depends on type: door's room for a key, capacity for a container, EFFECTS record for a readable, price for a sale item |
| `DR(r,d)` exits | 10 directions per room: room number; 100–199 locked; negative secret; 200+ show EFFECTS record |
| `CR(c)`, `CD(c)` | character's room and disposition (2 = hostile) |
| `OS`, `CS`, `NV` | seen-before flags for objects and characters, visit counts for rooms (long description only on the first visit, unless VERBOSE) |
| `SR(0..14)` | story registers: one counter or flag per puzzle or timed scene |
| `SN`, `SD`, `GP`, `CR`, `MC` | score, turns, gold, items carried, carry limit |

### Text storage

All prose lives in four random-access DOS text files of 207-byte records: `ROOM.DESC`, `OBJ.DESC` and `CHAR.DESC` (record number = room, object or character number) and `EFFECTS` (event messages). A record ending in a three-digit number and `@` continues in that record, so long descriptions chain through overflow records 51 and up. The printer (line 100) word-wraps to 80 columns and pauses with `[ MORE ]` every 20 lines. One record has a live substitution: the -R-Us store name is spliced into the uptown description.

### Save and restore

`SAVE` BSAVEs three raw memory ranges: a few zero-page bytes, the variable table and the string heap, using Applesoft's own pointers. `RESTORE` BLOADs them back. It is tiny and complete, and impossible to port as-is.

## Gaps, bugs and open questions

Finishing the game means writing about 274 more points of puzzles, the resurrection ending, and fixing the loose ends below.

### Unwritten content

- [ ] **Resurrection ending.** Who performs it (Gnolan? the wizard on his return from fishing?) and what happens after you are alive again.
- [ ] **Heart of Ice** (ingredient 2). The icy Mountain Top (50) is the obvious source, but no exit leads into it.
- [ ] **1 lb. Bedrock** (ingredient 4). Candidates: the Edge of World's exposed underside, or the steaming fissure in the hills (42).
- [ ] **1 qt. West Wind** (ingredient 5). Presumably caught at the palace gale; no container or verb for it yet.
- [ ] **Navel Lint from a Green Dragon** (ingredient 8). Dragon's Den exists, the dragon has no behaviour.
- [ ] **Persontrap and vine.** Room 34 has no exits and room 33 has no south exit, so the slowsand bridge to the tree cave cannot be built yet.
- [ ] **Hans' later role** (he follows you but does nothing past the castle), the caveman, Buff, the beer, sandwich, toothbrush and charm.
- [ ] **THROW/CAST** handler (26000) stops in a mangled line 26020.

### Bugs in `PARSER9.TXT`

- **Test start left on** (30583–30588): you begin in the Hills (44) with the robe, gauntlets, glasses, umbrella, suit, box, communicator and 40 G.P. The real start is the Dungeon with nothing.
- **Debug echo** (1400, 1440): every command prints its parse, e.g. `[GIVE BROACH TO RON]`, then `VERB #14`.
- **Palace points repeat** (4660): `SR(4)` is never set, so you get 8 points every time you enter the shack.
- **Prayer to the programmer or Infocom** (18010–18300): both checks fall straight through to an ordinary prayer.
- **COVER EYES WITH** (24030): when prompted, it stores the word type instead of the object number.
- **Status line** starts with "Dungeon" even when the game starts elsewhere.
- Typos in the prose: guarentee, shevles, tomarrow, ressurection, Elixer, fasion, enterance, indentical, and others.

### Open questions

- Keep the hard-coded room and object numbers in the puzzle code, or move to named objects and per-room scripts when porting?
- Keep the one-prayer limit and the instant deaths, or add `UNDO`?
- How much of the 1980s humour (the hotel scene, "male chauvinist swine") to keep as-is?
