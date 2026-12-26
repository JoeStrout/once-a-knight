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

The knight's path runs skeleton, then zombie, then living man, then the Baroness. The first eight steps are a single chain and all are coded. The note then asks for eight ingredients that can be gathered in any order. The original wrote four of them; the other four, the resurrection and the ending are designed new for the remake (see Act 3 and Act 4 of the Walkthrough). The remake has all eight.

```mermaid
flowchart TD
  escape["Escape the dungeon<br/><small>key, grate, free Hans</small>"] --> guard["Pass the guard<br/><small>wear robe + gauntlets</small>"]
  guard --> wind["Calm the wind<br/><small>Nilrem's chant</small>"]
  wind --> brain["New brain<br/><small>Brainz-R-Us, wizard</small>"]
  brain --> gnomes["Bribe the gnomes<br/><small>Veg-O-Matic</small>"]
  gnomes --> flesh["Regrow flesh<br/><small>Gnolan</small>"]
  flesh --> skin["Wear the skin<br/><small>zombie status</small>"]
  skin --> note["Read the note<br/><small>8-item recipe</small>"]
  note --> ingredients
  subgraph ingredients["Resurrection ingredients (dashed = new in the remake)"]
    i1["Healing Elixir<br/><small>pray in the pit</small>"]
    i2["Heart of Ice<br/><small>beam to the Mountain Top,<br/>charm the snowman</small>"]
    i3["Ember, for the flame<br/><small>volcano, in the box</small>"]
    i4["Bedrock<br/><small>gift for Ugo the caveman</small>"]
    i5["West Wind<br/><small>bottle from the Edge of World,<br/>filled in the gale</small>"]
    i6["Desire<br/><small>Cliff's flask; hide in the hotel</small>"]
    i7["Poison Saliva<br/><small>serpent + glasses</small>"]
    i8["Dragon navel lint<br/><small>persontrap, vine, sandwich</small>"]
  end
  ingredients --> res["Resurrection: false ending<br/><small>at most 300 points</small>"]
  res --> quiz["Cliff's quiz<br/><small>remember who you were, +50</small>"]
  quiz --> door["The inner castle<br/><small>Hans and the contraption</small>"]
  door --> baroness["Wake the Baroness<br/><small>+50, the real ending</small>"]
  classDef todo stroke-dasharray: 4 4
  class i2,i4,i5,i8,res,baroness todo
```

The note allows substitutions: the fiery ember stands in for "Flame 560 deg.", since the store's flame is only guaranteed past 200 degrees. Gathering the ember needs its own chain: the communicator, then the ship's suit and box, then the umbrella flight to the volcano. The Heart of Ice also needs the ship (its transporter), and the Navel Lint needs the persontrap and vine.

### Backstory (new in the remake)

The original never said why the knight is in the dungeon. Decided:

- Fifty years ago the knight fell in love with the old Baron's daughter, then 18, and the Baron threw him into the dungeon. She got the wizard, a young man then, to cast a spell that would wake the knight in 50 years, whatever state he was in.
- The knight died in the dungeon long before the spell came due. Twenty years on, the Baron died of natural causes and his daughter became the Baroness. She asked the wizard to undo the spell, and he couldn't. So he put her into a deep, ageless sleep in a vault deep in the castle, to wait for her knight.
- The wizard has since forgotten all of it, and the townspeople never knew. To them the castle has stood empty for 30 years, since the old Baron died and the new Baroness disappeared.
- The gate guard is Cliff. Asked about him, townsfolk say "Oh, that's Cliff. He just keeps showing up for work." With the right prompting, Cliff mentions the back pay he's going to collect someday.
- Hans is in the dungeon by mistake. He was meant to report for punishment (the speeding ticket) to the next barony over, but showed up here instead, and Cliff, being an obliging sort, shrugged and tossed him in the dungeon.
- **Names.** The knight is **Sir Ossian** (a real legendary name; *os* is Latin for bone, for anyone who notices). The Baroness is **Constance**, who kept faith for thirty years. The knight's warhorse, a mighty charger, was named **Biscuit**. Nobody in the game uses the knight's name until Cliff's quiz: your brain came from Brainz-R-Us, so you don't know it either, and the game calls you by name only after Cliff says "Sir Ossian!"
- **The verse.** Ossian once sent Constance a verse, and as he lay dying in the dungeon he scratched it into the wall. It doesn't scan, but it's heartfelt. Its last line is the promise that wakes her:

  > *Though stone may hold me, chains may bind,*
  > *And years may leave but bones behind,*
  > *Wait for me, Constance, day and night:*
  > *Once a knight, forever your knight.*

- **Her answer.** Constance had a reply carved into the headboard of the bed she sleeps in, echoing his verse, for him to find if he ever came:

  > *Though sleep may hold me, spells may bind,*
  > *And years may leave the world behind,*
  > *I'll wait for you, love, day and night,*
  > *To hear the promise of my knight.*

- **Cliff's orders.** Before her sleep, Constance gave Cliff the steel door's key and orders to let her knight into the castle and give him the key, and no one else, without saying why. Cliff believes she "went off somewhere" (as he already says in the game), and has no idea why the door matters; he just keeps the key, as he keeps the gate. Fifty years is a long time and anyone could claim to be the knight, so he asks three questions only the knight would know (see Act 4). Cliff also carries a flask, which he swigs from while chatting, and is forever searching for something he knows he's forgotten (the orders, mostly; later, his flask too).
- The brooch is a nod to *The Gift of the Magi*. A faint inscription on the back reads "...ever yours, C—nst—ce", readable from the start; whoever buys it will show it to you again if asked about it, but you can never get it back. It was her token of love to the knight, and his most treasured possession in the dungeon; he has to pawn it to be rebuilt. She, in turn, gave up a token of his to be reunited with him: a small bronze statuette of his warhorse. She paid the wizard with it for the sleep spell, and he decided it made a good bookend for his shelf. It's in the Wizard's Shack, not listed; you spot it by examining the bookcase. (Done, as scenery the wizard won't let you take; once you have your brain, examining it stirs a memory.) The moral: tokens of love matter less than deeds, and being together.

Details already in the game that fit:

- The guard kills any skeleton on sight. Suggestion: it's the old Baron's standing order (he learned of the spell), and nobody ever cancelled it.
- The steel door in the Guard Room is "locked for some unfathomable reason". It leads to the castle hall, and on to the Baroness.
- The gold brooch "looking very out of place" in the dungeon trash: her token, which the player has to sell for the brain money.
- The dungeon's budget cutbacks: nobody has paid for anything in 30 years.

### The ending (new in the remake)

- **False ending.** When the resurrection makes you a living man, the game prints "Congratulations!" and your score (at most 300 by then), but doesn't end: you're still at the prompt. You can walk around, and the townspeople congratulate you and welcome you back. The player has to realize the game isn't really over.
- **Real ending.** Getting into the inner castle, and through the vault door to the Sleep Chamber, is the last puzzle. Wake the Baroness, now 38 (she was 18 when they met): 100 points in all (50 for Cliff's quiz, 50 for the ending) and the real ending.
- **Remember who you were.** Once you're alive, talking to Cliff starts his quiz: her name, your horse's name, and what she gave you to remember her by. Each memory comes back from something you can examine (the brooch, the statuette). Pass, and he hails you as Sir Ossian and hands over the steel key. See Act 4.
- **Hans solves it.** In the Mechanical Room is a horrendously complicated-looking contraption, a piece of German engineering with its instructions in German, around a vault door with no handle. Hans says "Oh ya, ve yust do zis" and solves it instantly. The German is the clue to go and fetch Hans if he isn't with you. So you need Hans at the end: let him follow you the whole game, leave him somewhere with WAIT and fetch him with FOLLOW, or leave him in the dungeon at the start and rescue him at the end through the steel door (then you miss his help with Cliff's flask and the persontrap, and his comic relief).
- **Hans can never be lost for good.** Where the player goes somewhere Hans can't follow, he's waiting afterwards:
  - **The transporter:** Hans is left behind when you beam up to the ship, and is there when you beam back down.
  - **The umbrella flight:** only you hold the open umbrella, so only you are blown into the volcano. Hans stays in the grasslands; find him there when you get back to town.
  - **The spike pit:** Hans falls in too, but somehow avoids the spikes; he's trapped with you. When you pray, Mercury saves him as well.
  - **The persontrap:** Hans senses it and lags behind, so he's at the rim to pull you out (see the Navel Lint).
  - **The Mountain Top:** like the ship, he waits wherever you first beamed up from.
- **The brooch pays off** with the Gift of the Magi exchange: each gave up the other's token, and the ending says what matters more.
- So everything before the resurrection is worth at most 300 points, and Act 4 the last 100.

## Map

The world has 55 rooms in seven regions, all decoded from `ROOM.INFO`, plus four new ones in the inner castle (56-59) for the ending. The castle sits at the centre: the town runs north of it, the grasslands and palace west of town, the forest and jungle south-west, the hills and mountains east, and a spaceship in orbit is reached only by transporter.

Exit notation: a negative exit is a secret door found by `LOOK`; 100–199 is a locked door; 200+ prints an EFFECTS message instead of moving you.

| # | Room | Exits | Notes |
| --- | --- | --- | --- |
| **Castle** |  |  |  |
| 1 | Dungeon | N (locked), W (secret grate) | Start. Hans chained here; brooch hidden in the filth; the verse under the grime on the wall |
| 4 | Guard Room | S 1, W 5, N 57 (steel door, locked) | Gauntlets, sandwich; the steel door opens with Cliff's steel key |
| 5 | Bathroom | E 4, W 2 | Window is missing: the way out |
| 2 | West of Castle | N 6, E 1, S 23, W 3, NE 6, SW 23 | Grate back into the dungeon (too small for Hans) |
| 3 | Run-Down Shack | E 2, S 23 | Key, toothbrush, robe |
| 6 | Castle Gate | N 8, E 39, W 2, NE 41, SW 2, NW 19, S 56 | Cliff the guard kills a visible skeleton; his flask. He blocks the castle gate (S, new) until you pass his quiz |
| 56 | Castle Courtyard | N 6, S 57 | New. Dry fountain, weeds |
| 57 | Castle Hall | N 56, E 58, S 4 (steel door) | New. Banners with the sun from the brooch, the banquet table, the chandelier |
| 58 | Mechanical Room | W 57, S 59 (vault door) | New. The contraption: red-herring controls, the German plate, the vault door only Hans can open |
| 59 | Sleep Chamber | N 58 | New. The Baroness asleep |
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
| 17 | Edge of World | S 15 | Unfinished edge of creation, blue grid below; corked bottle wedged in the grid |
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
| 34 | Persontrap | none | Vine hidden here; lasso a root (or Hans) to climb out |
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
| 54 | Cave | S 43 | Ugo the caveman; pillow rock, bed rock, chair rock |
| 45 | Cave Entrance | E 46, D 40 | Gnome guards and their captain |
| 46 | Gnome Shaft | W 45 | Gnolan |
| 47 | Volcano | D 48 | Umbrella flight lands here; ember |
| 48 | In the Magma | W 49, U 47 | Needs the suit |
| 49 | Still in the Magma | E 48, W 42 |  |
| 50 | Mountain Top | D 41 | Ice slide; reached only by transporter; the snowman |
| **Spaceship** |  |  |  |
| 53 | Transporter Room | N back to where you beamed from, W 52 | Asking Scotty for the mountain beams you to 50 |
| 52 | Corridor | E 53, W 51 | Security alert; a viewport shows a snowy peak below |
| 51 | Locker | E 52 | Environment suit, metal box |

## Characters

The original has 22 characters; 23-25 are new in the remake. Hostile ones (the serpent and the dragon) are flagged in `CHAR.INFO`; the rest are neutral. Six will buy items from you: the bartender, Ian, the proprietor, the wizard, the gnome captain and Gnolan.

| # | Name | Where | Role |
| --- | --- | --- | --- |
| 1 | Hans | Dungeon (chained) | Fellow prisoner in jail for a speeding ticket (in the wrong barony); German-accented comic sidekick who follows you once freed; can distract Cliff, pulls you out of the persontrap, and solves the final puzzle |
| 2 | Bartender | Tavern | Buys items |
| 3 | Guard (Cliff) | Castle Gate | Kills you if he sees bone (wear robe and gauntlets, or the ship's suit); his flask holds the Desire; quizzes you for the steel key |
| 4 | Nilrem | Tavern | Young show-off magician; walks to the palace and speaks the wind-calming chant |
| 5 | Ron | Ron Company | Sells the Veg-O-Matic |
| 6 | Ian | Umbrella Shop | Sells the umbrella |
| 7 | Proprietor | -R-Us store | Sells whichever item the store currently stocks |
| 8 | Evangelist | In Town (13) | Begs coins for Zeus; paying him buys prayer hints |
| 9 | Buff | McSlop | Counter girl; offers cooking mini-game (the money for the charm) |
| 10, 11 | Man, Woman | Happy Hotel | The couple; the source of Desire |
| 12 | Wizard | Wizard's Shack | Absent-minded, demon on his beard; installs your new brain, sends you to Gnolan |
| 13 | Sserpent | Dead End | Spits blinding venom; the source of Poison Saliva |
| 14 | Mercury | Appears on prayer | Messenger god; heals you once, gives the elixir |
| 15 | Chief | Tribal Village | Speaks in equations |
| 16 | Warriors | Tribal Village | Chant "Y = mx + b"; kill you if you take the ornament too soon |
| 17 | Tribespeople | Tribal Village | Argue over your E = mc² answer |
| 18 | Dragon | Dragon's Den | Green dragon; the sandwich puts it in a food coma, belly up: the source of Navel Lint |
| 19 | Captain | Cave Entrance | Gnome guard captain |
| 20 | Gnome | Cave Entrance | Second gnome guard |
| 21 | Gnolan | Gnome Shaft | Gnome inventor who regrows your flesh |
| 22 | Caveman (Ugo) | Cave (54) | "Ugo buga"; trades a rock for a gift: the source of Bedrock |
| 23 | Snowman | Mountain Top (50) | New in the remake. A lovelorn Abominable Snowman whose heart has frozen; the charm makes him charming, and he gives up his Heart of Ice |
| 24 | Scotty | Transporter (voice only) | Answers the communicator and the transporter room; beams you to the mountain if asked |
| 25 | Baroness Constance | Sleep Chamber (59) | Asleep for 30 years, waiting for her knight |

## Objects

There are 26 objects. Prices are in gold pieces (G.P.); the brooch is the main source of money (sell it for 45). Several objects start nowhere (location 0) and appear when a puzzle is solved.

| # | Object | Starts | Price | Use |
| --- | --- | --- | --- | --- |
| 1 | Brooch | Dungeon, hidden | sells for 45 | Starting cash; its faint inscription names Constance (quiz answer 1) |
| 2 | Key | Shack |  | Unlocks the dungeon door and Hans' shackles |
| 3 | Toothbrush | Shack |  | Gift for Ugo, who trades the bed rock for it |
| 4 | Robe | Shack |  | Hides your bones from the guard; raises carry limit from 5 to 10 |
| 5 | Hans | Dungeon |  | Chained prisoner; becomes character 1 when freed |
| 6 | Gauntlets | Guard Room |  | Hide your bony hands from the guard |
| 7 | Sandwich | Guard Room |  | Drop it into the dragon's den: food coma |
| 8 | Beer | Bartender | 1 | None yet |
| 9 | Glasses | Tavern |  | Two shot glasses: cover your eyes with them to catch the serpent's saliva |
| 10 | Veg-O-Matic | Ron | 15 | Bribe for the gnome guards |
| 11 | Umbrella | Ian | free | Open it in the gale to fly to the volcano (it survives); its crook handle hooks the bottle at the Edge of World |
| 12 | Charm | -R-Us store | 10 | Stock while the store is Charmz-R-Us; give it to the snowman |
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
| 26 | Vine | Persontrap, hidden |  | Lasso a root to climb out of the persontrap; then bridges the slowsand to reach the tree cave and dragon |

New in the remake (numbers continue the original's):

| # | Object | Starts | Use |
| --- | --- | --- | --- |
| 27 | Statuette | Wizard's Shack, on the bookcase | Constance's token: your bronze warhorse, now a bookend. Once you're alive, examining it brings back his name, Biscuit (quiz answer 2). The wizard won't part with it |
| 28 | Verse | Dungeon wall, under the grime (scenery) | Search, read or clean the wall. Its last line is what wakes the Baroness |
| 29 | Bottle | Edge of World, wedged in the grid | A corked quart bottle; hook it with the umbrella. Holds the message; empty, it holds the West Wind |
| 30 | Message | In the bottle | The creator's note to self, "TODO: finish this bit" |
| 31 | Flask | Cliff | Swiped while he's distracted; holds the Desire |
| 32 | Bed rock | Ugo's cave | Ingredient 4. Heavy: you lug it, and can't take it up hills, stairs or the umbrella flight |
| 33 | Heart of Ice | from the snowman | Ingredient 2 |
| 34 | Navel lint | Dragon's Den | Ingredient 8 |
| 35 | Steel key | Cliff | Opens the steel door, once you pass his quiz |
| 36 | Mirror | Bathroom (scenery) | Shows your current state: bare bones, zombie, or Sir Ossian (more or less) |

Object types: 0 plain, 1 container, 2 wearable, 3 readable, 4 food, 5 substance, 6 key, 7 a person as object. A type of 10 or more means "sellable for that many G.P."

## Walkthrough

The game runs in four acts: escape as a skeleton, get rebuilt into a zombie, gather the ingredients for resurrection, then remember who you were and wake the Baroness. Each step gives the commands and points (262 of the 400 are coded), how a player could work it out without trying random things, what's missing, and where the remake stands. Spoilers throughout.

### Act 1: the skeleton

**1. Get out of the dungeon.** `SEARCH TRASH` finds the brooch. Go `WEST` through the grate, then `WEST` to the shack for the key, robe and toothbrush. Come back and `UNLOCK DOOR`.

- Clues: the dungeon text points out the grate and the filthy floor. The door is plainly locked, and the shack's key is a "skeleton key". In the original, `LOOK` found the grate as a secret door; in the remake it's in plain sight.
- Remake: done. To add: `EXAMINE WALL` (or `SEARCH WALL`) scrapes the grime off the verse, and examining the brooch shows its faint inscription. Neither matters until Act 4.

**2. Free Hans (5 points, when he reaches West of Castle with you).** `FREE HANS` with the key, then `NORTH`, `WEST` into the bathroom and `WEST` out of the missing window. Hans follows.

- Clues: the shackles have keyholes. Hans complains that the grate is too small for him, which sends you looking for another way out, and the guard room's door says "comfort station".
- Missing: a reason to bother. Hans does nothing useful later. (Now designed: he's needed at the steel door, and can help with the flask and the persontrap.)
- Remake: done, plus orders (`tests/serpent.cmds`). `HANS, WAIT` leaves him where he is ("Hans is sitting here, waiting for you"); `HANS, FOLLOW ME` brings him along again. Other forms work too: `TELL HANS TO WAIT`, `ASK HANS TO STAY`, `HANS WAIT`, or just saying "wait", "stay", "follow", "come on" or "let's go" near him. Any other order gets "Ach, I am not your butler." The library turns "X, do this" into `TELL X TO DO THIS`, and a character's `order` hook answers it.

**3. Get past the gate guard (15 points on first reaching the gate).** `WEAR ROBE` and `WEAR GAUNTLETS` before going north from West of Castle.

- Clues: you learn by dying. The death message names what gave you away: your skeletal form without the robe, your bony hands without the gauntlets. The robe has a hood.
- Missing: any warning before the first death. From West of Castle you could see the guard eyeing everything that comes up the road, or the first meeting could just send you fleeing.
- Remake: done: WEAR and REMOVE, and the guard, who kills you with the original's text (no zombie-flesh case yet). The ship's suit is a disguise too (he remarks on it once); it can't be worn along with the robe or gauntlets. The text calls him "the guard" until you learn that he's Cliff (from him, from the bartender, or by calling him that).

**4. Raise money.** `SELL BROOCH` to the bartender, Ian, the proprietor (or later the wizard, captain or Gnolan) for 45 gold pieces.

- Clues: the brooch is plainly valuable (gold and a ruby), and the first thing you try to buy fails for lack of money.
- Missing: a warning about the tight budget. The brain (19), the Veg-O-Matic (15) and the skin (9) cost 43, leaving 2 spare for beer or the evangelist's hints. Buying the charm (10) makes the game unwinnable without playing the mini-game. The store flame (7) no longer does: the proprietor will grudgingly refund it (the Satisfaction Guarantee), if you sell, give, return or trade it to him, or ask for a refund. `goals` hints when you can no longer afford what you need; it counts the charm only if the brooch sells for enough to cover it (53), since at 45 that isn't the player's doing. The bartender has vague rumors about bottles, dragons, serpents and ice, but no help with the elixir.
- Done: a McSlop cooking mini-game, with which you can earn up to 10 G.P. It runs only in Mini Micro (`oak-ms/minigame.ms`). Buff is short-staffed, and says so; ask her about a job, or `OFFER TO HELP`, to play it. There's no limit yet on how many shifts you can work. In a 3-minute shift, you grill, fry and assemble orders, and serve them by ticket number; each earns up to 10 points for accuracy, less for making the customer wait, and pays 1 G.P. per 10 points. It's needed: the charm (10) is required for the Heart of Ice, so essentials plus the charm cost 53, more than the brooch brings. (On the command line, the testing command `CHEAT` gives money instead.)
- Whoever buys the brooch keeps it. Asked about it later, they show it to you briefly (for the inscription), but never sell it back. So Gnolan and the captain, who can't both be revisited, won't buy it: "We deal in gadgets, not jewelry." That leaves the bartender, Ian, the proprietor and the wizard (who is back by Act 4).
- Remake: done.

### Act 2: rebuilding

**5. Decide to see the wizard.** Nothing to type: this is the player realizing where to go.

- Clues: In Town says there's a magnificent palace to the west "but you wouldn't be interested in that". The grasslands get windier toward it. In the remake, Nilrem says he's off to see a wizard.
- Missing: a goal. Nothing says you want to be alive again, or that anyone could help. The intro could end with a wish to get your body back, and the bartender could gossip about a wizard in the palace who can fix anything, if you can get through the wind.
- Remake: Nilrem's line, and the bartender's gossip (`ASK BARTENDER ABOUT WIZARD`, or about the wind, the palace or Nilrem): the wizard in the palace can fix anything (the townspeople all believe in the palace), his people have magic words for the wind, and Nilrem claims to know them. The intro still states no goal.

**6. Calm the gale (8 points on reaching the wizard).** Go into the tavern while Nilrem is there; about four turns later he walks off west. Follow him to Grasslands Near Palace and watch him chant. Then `SAY "FRIPPIN ON THE JIM JAM"`, `SAY "FOOTEN ON THE WAZZA"`, and go `WEST` at once.

- Clues: the wind blows you back to town if you try without the chant. Nilrem's walk announces itself ("Nilrem is heading towards the palace to the west"). "The wind picks up again" shows that the calm is brief.
- Missing: a second chance. Nilrem walks only once, the first time you see him; miss it and nothing teaches the chant. He could set out again whenever you come into the tavern, or the ladies could quote it.
- Remake: done, with the second chance: Nilrem spends ten turns at the wizard's, walks back to the tavern, and sets out again the next time you find him there. He goes fission with the wizard only if you've heard the whole chant (from him or the wizard, or by saying it); otherwise he keeps making his trips until you have, then vanishes the next time you're not looking (`nilrem.chantHeard`). The wizard also recites the chant if asked about the wind. The 8 points come once (the original repeated them).

**7. Get a brain (12 points).** Leave and re-enter the -R-Us store until it is Brainz-R-Us. `BUY BRAIN` (19), then `GIVE BRAIN TO WIZARD`.

- Clues: the store's name changes in the uptown description as you pass. In the remake, the proprietor says to step outside and come back for new stock.
- Missing: any reason to buy a brain. The wizard's only reply in the original is "Yes, isn't it?" to `HELLO`. He should lay out the plan one step at a time, in keeping with his absent-mindedness: a brain first ("can't do a thing with someone thinking through an empty skull"), and where to get one.
- Remake: done. The wizard's "Yes, isn't it?" to HELLO is kept, but then he notices you and asks for a brain (and says where to get one). Giving it uses the original's text and 12 points.

**8. Get past the gnome guards (10 points).** `BUY VEG-O-MATIC` from Ron (15). Go to the Cave Entrance (from the castle gate: `EAST`, `EAST`, `UP`). `GIVE VEG-O-MATIC TO CAPTAIN`, then go `EAST` on the very next turn.

- Clues: the cave entrance rings with machinery and odd contraptions. The guards turn down any other gift "with a very bored expression". Ron pitches the gadget.
- Missing: why go to the cave at all. After the brain, the wizard should send you to his friend Gnolan, the gnome inventor in the mountain, and mention that the guards can't resist a gadget.
- Trap: the guards play with the Veg-O-Matic for two turns, then pocket it, and Ron has only one. You can't get back into the shaft later either. Miss the window and the game is unwinnable. (Softened in the remake; see below.)
- Remake: done. The captain and the second guard block the way east until you give either of them the Veg-O-Matic; anything else gets the bored refusal. The trap is kept (two turns, then they pocket it), but the gift's text now says "For the moment, they have eyes for nothing else." 10 points, once. Missing the window, or visiting Gnolan before the wizard sends you, no longer loses the game: once the wizard has sent you to Gnolan, tell the guards so and they let you in, since you've already paid. Before that, the captain says nobody gets in "unless somebody important sent you". He won't sell the gadget back.

**9. Regrow flesh (25 points).** In the Gnome Shaft, say anything with WIZARD in it (`SAY "THE WIZARD SENT ME"`). `REMOVE ROBE` when Gnolan asks, then wait about eight turns.

- Clues: Gnolan's "Very busy today; come back tomorrow" repeats each turn until you name-drop. He asks plainly for the robe to come off.
- Missing: the name to drop. The wizard should say "Tell Gnolan I sent you."
- Side effects: the wizard leaves the shack (and Nilrem with him, if you've heard his chant), and the note appears there. Put the robe back on before the gate: the guard reacts to zombie flesh too.
- Remake: done, with the original's text and turn count (about ten turns from the name-drop). Gnolan wants anything off your bones, suit, robe, gauntlets or skin, and names it. A trap softened: once he has begun, he won't let you leave until he's done. Before that you can come and go: the guards let you back in once you say the wizard sent you. New: he won't start without a brain. He raps on your skull, hears the echo, and sends you to the wizard (`goals` says so), and the guards are told to let you back in, since they have your only gadget; when you return with a brain he starts at once. He finishes by sending you to the wizard. The wizard and the demon vanish (and Nilrem, once you know the chant), the note appears (under a petrified toad), and the shack's ingredients, books and statuette are still not to be taken ("wizards have a way of noticing"). The gate guard now gasps at your flesh, or, once you have your skin, notices that you aren't breathing.

**10. Put on skin.** At Skinz-R-Us, `BUY SKIN` (9), then `WEAR SKIN` once your flesh is back: "zombie status".

- Clues: worn too early, the skin "hangs loosely on your frame... you're just skin and bones!"
- Missing: a reason to buy it. This belongs in the wizard's plan too. (Done: he mentions skin after Gnolan.)
- Remake: done. Worn too early, it hangs loose (and Gnolan asks you to take it off); after your flesh is back it seals on for good and leaves your inventory.

**11. Read the note.** Go back to the Wizard's Shack and `READ NOTE`: the wizard has "gone fission" and lists eight ingredients for the resurrection.

- Missing: anything sending you back. Gnolan could finish with "Off you go; the wizard will want to see how you turned out."
- Remake: done, with that line. READ NOTE (or examine it) gives the original's text.

### Act 3: the ingredients

The note's list is the guide from here on. The original wrote four ingredients (the elixir, the ember, the saliva and Desire); the other four are designed new for the remake, marked "(new)" below. The remake has all eight. The elixir comes first in practice, because the path it opens leads to the communicator, the ship and the jungle beyond.

**Healing Elixir (15 points).** From Fork in Path, go `EAST`, then `SOUTHEAST` into the spike pit. `PRAY`: Mercury heals you, hands you the elixir, and sets you on a new path east (55), which opens the jungle.

- Clues: you're impaled with no way out, and `DIAGNOSE` says you're in pretty bad shape. The evangelist's first paid hint is "Only pray when you're very, very hurt." New: if you've met him and try six futile things in the pit, the narrator says, once, "You wonder what the evangelist would have to say about this." Decided: if you haven't met him you're probably stuck, and that's OK; Hans tries to help, but gives no hint.
- Not a trap after all: praying anywhere else first gets Mercury's scolding ("don't bug us any more"), and after that only the pit gets an answer, but the pit prayer is always answered (`PARSER9.TXT` 18505).
- Remake: done (`tests/pit.cmds`). `PRAY` works anywhere, as above; `DIAGNOSE` (or `STATUS`) gives the "pretty bad shape" clue in the pit and your state elsewhere. Hans tumbles in after you and Mercury saves him too. The elixir can't be drunk ("Best to save it"), and it's the first item checked off in `goals`. Praying to the programmer or Infocom gives its own not-much-help reply, fixing the original's fall-through.

**Flame 560 deg., via the ember (12 + 10 points).** The longest chain:

1. In the Tribal Village (east of Another Fork), `READ TREE` shows equations ending in "E = ?". `SAY "E = MC^2"`. While the tribe argues, `GET ORNAMENT` (it becomes the communicator), then leave within about nine turns or be adopted for life.
2. `OPEN COMMUNICATOR` (a Scottish voice says "Aye, sir"), then `SAY "BEAM ME UP SCOTTY"`: 12 points the first time. In the ship's locker, `GET SUIT` and `GET BOX`. `NORTH` on the transporter platform beams you back to where you left from.
3. `WEAR SUIT`, `OPEN UMBRELLA`, and walk west from the windy grasslands (20) into the gale (or open it there): it carries you to the volcano (10 points). Without the suit, you burn.
4. `PUT EMBER IN BOX`. Held bare without the suit, it kills you; with the suit, it burns what else you carry (not what you wear), one thing at a time.
5. `DOWN` into the magma, `WEST`, `WEST` to the steaming fissure in the hills.

- Clues: the chief speaks in equations, the warriors chant "Y = mx + b", and the tree asks "E = ?". Taking the ornament too early is fatal, which teaches the order. The voice from Scotland suggests Scotty. Grasslands Near Palace warns of being "blown over like a beach umbrella". The ember is "HOT"; the box is an inch-thick metal box.
- Decided: no further clue that the ember is the flame. The store's is guaranteed only past 200 degrees, the note allows "some substitution", and `goals` checks the line off once you hold the ember. Buying the store flame costs money you can't spare.
- Decided: the umbrella survives the flight (battered but usable), since it's needed again for the bottle at the Edge of World.
- Remake: steps 1 and 2 are done (`tests/tribe.cmds`), and steps 3 to 5 (`tests/ember.cmds`):
  - The flight: walking into the gale (from 20, or out of the wizard's shack) with the open umbrella, or opening it in the gale, unless Nilrem's chant has calmed it. Without the suit you die on landing. With one of Ugo's rocks you stay on the ground. Hans stays where he was. The umbrella lands closed, "a little battered and singed".
  - The volcano's text now says the only way out is down. Taking off the suit in the volcano or the magma is fatal.
  - The ember: too hot to pick up without the suit on. Once you hold it bare, after one safe turn, each turn has an even chance of burning one thing you carry that burns (the sandwich, beer, umbrella, charm, brain, skin, Veg-O-Matic, note or toothbrush; never what you wear, nor the robe and gauntlets, since you have to take them off to put on the suit). Taking the suit off while holding it is fatal. The robe's pocket refuses it.
  - The box holds the ember, but not alongside anything that burns ("It would go up in flames"), either way round.
  - Burning the umbrella, charm, brain, skin or Veg-O-Matic makes `goals` say you've missed your chance. Climbing out of 49 W into the fissure has its own message, and the fissure is scenery.
  - The ember checks off "Flame 560 deg." in `goals`. No points for the ember itself; bringing it to the Wizard's Shack is worth 10 (`tests/resurrection.cmds`).
  - The village: `READ TREE` (or the carvings) shows "E = ?". `SAY "E = MC^2"` (or E=MC2, MC SQUARED and the like, or ask the chief about it) starts the argument: 10 points, new. Taking the ornament before that is fatal, as in the original; `GET ALL` leaves it alone. The chief speaks only in equations ("Sqr (-1)" for anything he doesn't know).
  - The argument runs nine turns, as in the original, and if you're still in the village then, the tribe adopts you. If they settle it while you're away, the ornament is guarded again; say it again to start them off (no more points).
  - `OPEN COMMUNICATOR`, then `SAY "BEAM ME UP, SCOTTY"` (or just "beam me up", or `SCOTTY, BEAM ME UP`): 12 points the first time. Closed, it does nothing ("keeps its own counsel"). Open, it answers what you say, when nobody else is there to.
  - Scotty, a voice in the transporter room, answers questions, and beams you down to the mountain if asked (see Heart of Ice), or back down. The platform (`NORTH`) returns you to where you beamed up from. Hans can't come; he stays where he was.
  - Scotty won't beam you out of a cave or a pit (the gnome shaft, Ugo's cave, the persontrap, the dragon's den, the magma: "I cannae get a lock on ye through all that rock"), which keeps the persontrap's puzzle, or while you carry one of Ugo's rocks ("Ye cannae change the laws of physics!").
  - The ship: south in the corridor (the footsteps) is refused, and the viewport shows the snowy peak. In the locker, the suit (wearable; its label says "Fireproof to 2000 degrees") and the box (holds 7).

**Poison Saliva (14 points).** `COVER EYES WITH GLASSES` (the tavern's shot glasses) before entering the Dead End (from Fork in Path: `SOUTH`, `SOUTHWEST`, `NORTHWEST`). The serpent spits into the glasses. Leave the next turn.

- Clues: covering your eyes with the robe or suit leaves you unable to see, so the cover must be something you can see through (a nod to the towel in *Hitchhiker's Guide*, with a twist: the cover also has to catch the saliva). The suit's visor protects your eyes too, but the saliva splashes off it into the dirt ("such a waste"), which hints that you should be catching it, not blocking it; stay another turn and the serpent bites. The chief's shades are no help: they're painted on. Without cover, the serpent blinds you, and you can't move blind, so it bites you next turn: death teaches the spitting. New in the remake: the narrow path (27) has "a low, dangerous hissing" from the northwest, and the first time you're there a blinded monkey stumbles out of the Dead End, rubbing its eyes.
- Missing: a warning before the first visit, such as hissing heard from the narrow path, or a blinded animal stumbling past.
- Remake: done (`tests/serpent.cmds`). `COVER EYES WITH GLASSES`, `WEAR GLASSES` and `PUT GLASSES OVER EYES` all work (`UNCOVER EYES` or `REMOVE GLASSES` undoes it). The robe (its hood), the gauntlets, or your hands while wearing the gauntlets cover your eyes too, but then you can't see: `LOOK`, `EXAMINE` and the like get "You can't see anything", and walking gets "You can't see where you're going", until you `UNCOVER EYES` (or remove what covers them). Bare bony fingers are "mostly gaps". Walking into the Dead End blind (only possible with `FLEE`) gets you bitten at once, as in the original. `FLEE` (or `RUN AWAY`) takes a random obvious exit, even blind; fleeing the Dead End after the serpent blinds you saves you, and your sight comes back once you're out. The saliva sits in the glasses (you can't pick it up or wear the full glasses), and the note's checklist ticks it off. Any command in the Dead End takes a turn, `INVENTORY` included, so the serpent bites if you linger. Once the serpent has spat, the full glasses come down from your eyes by themselves, so if you come back, it blinds you again.

**Desire.** First get a flask. Chat with Cliff at the gate (in disguise): he takes a swig from his flask and sets it on the gatepost. `SAY "LOOK, A SKELETON!"` and he whirls around, polearm ready, scanning the road for a turn; `GET FLASK` on that turn. Then, from the hills behind the hotel (44), go `WEST` up the fire escape into the hotel room, and `HIDE` on the very next turn. The couple come in, and Desire appears on the floor four or five turns after you arrived: `PUT DESIRE IN FLASK` before it fades. Leave once they're snoring.

- The flask trick is distraction, a new kind of puzzle (we've used buying, selling and gifts already). Hans can be the distraction too ("Hans, talk to the guard"). Taking the flask while Cliff is watching gets "Hey! That's mine." Cliff's obsession with skeletons is what makes the shout work, which is funny coming from one in a robe.
- Clues: Cliff's swig, and his gaze that keeps searching the road. The note asks for "1 flask Desire". The clerk's "no vacancy; try again in an hour or two" and the large bed. Not hiding is fatal.
- Missing: a warning before the couple arrives. Now the turn you arrive you hear "footsteps coming this way, and a giggle" in the hall.
- Remake: done (`tests/desire.cmds`). Cliff's tin flask hangs at his belt (his description says so); `GET FLASK` there gets "he'd notice". Any chat with him (`TALK`, `HELLO`, or asking about any topic he knows) brings out the swig: he finds the flask empty and sets it on the gatepost, where it's listed. Take it while he's watching and he snatches it back to his belt, so you must chat again. A shout is any `SAY` (or `SHOUT`, `YELL` ...) that mentions a skeleton (or bones, undead, zombie) along with a word like look, there, behind, help or quick; plain talk of skeletons gets his usual answer. He looks away for one turn, then "Probably nothing"; a second shout gets "I'll get you this time". `HANS, TALK TO THE GUARD` (or distract, argue with, ...) has Hans argue about his speeding ticket ("Didn't I lock you up?" "Zat is exactly my point!") for three turns. Once the flask is gone, Cliff pats his belt, and asked about it, "Had it a minute ago". When you leave, a flask still on the gatepost goes back on his belt.
- Remake, the hotel: the fire escape is scenery (`CLIMB FIRE ESCAPE` or `UP` goes in). `HIDE` (or `GET UNDER BED`, `GO BENEATH BED`, `CRAWL UNDER BED`; get, go, lie, climb, slide or squeeze, under, beneath, underneath or below) the next turn, as in the original; Hans squeezes in too, if he's there. The scene runs as the original's (PARSER9 1850-1869): the couple come in on your second turn, Desire appears on your fifth and fades at the end of your seventh, and they snore on your eighth. Out from under the bed (`COME OUT`, or any direction, which only brings you out) at any point from their arrival until the snoring, and they kill you. `GET DESIRE`, `PUT DESIRE IN FLASK`, `FILL FLASK WITH DESIRE` all work from under the bed (14); without the flask it "slips through your fingers like smoke", and the elixir's flask or anything else won't do. Leave before you have it and the scene starts over next time; once it's in the flask, the room stays quiet. `HIDE` anywhere else: "Hiding from your problems will not solve them!" (the original's), and `HIDE` something: "It's not nice to hide things from people." Text fixes from the original: "a young couple", "oscillations", "men's", "that she is".

**Bedrock (new).** In Ugo's cave (54, north of Base of a Cliff), rocks are arranged as furniture: one for a pillow, one for a bed, one for a chair. They aren't listed (`salient = false`), and if you try to take one, Ugo stops you. `GIVE TOOTHBRUSH TO UGO` (he grins, showing why he needed it) and he looks happy: "You take gift! Pillow rock, bed rock, chair rock?" Then `SAY "BED ROCK"` (or ask for it, or `GET BED ROCK`) and it goes into your inventory as "bed rock". Other gifts get "Ugo buga" and a shake of the head.

- The bed rock is heavy. While you carry it, movement messages change: "You go north" becomes "You lug the bed rock with you north." Some ways are closed to you while you carry it: anything uphill or up stairs (40 U to the cave entrance, 36 U into the tree, the hotel's fire escape), flying with the umbrella, and so on. The refusal should say why ("Not with that rock, you won't").
- You can drop it anywhere and pick it up later, but in the end you must lug it to the wizard's shack. The route from the cave (43, 42, 41, 39, the gate, town, the grasslands) has no uphill step.
- Decided: with the rock in your arms, the gale can't blow you back, so you can walk from 21 into the shack without the chant ("For once, the wind can't budge you"). It's a reward for the lugging. You may do this without ever having heard the chant, and then leave the rock there; so Nilrem keeps walking until you've heard him (see step 6).
- Asking for the pillow or chair rock gets you that one instead, and the note doesn't want it.
- Clues: the pun, once the player looks at the rocks (the cave text mentions "the furniture (all of it rocks)"). Ugo's furry green teeth, and asking him about them (he scrubs at them with a twig, then flings it in the fire).
- Decided: you can trade back. Give Ugo the wrong rock and he puts it back and asks you to pick again. You can carry only one rock at a time.
- Remake: done (`tests/ugo.cmds`), 10 points for the bed rock. `SAY "BED ROCK"`, `ASK UGO FOR THE BED ROCK` and `GET BED ROCK` all work once he has the toothbrush. All three rocks are heavy. Closed while carrying one: 40 U (the steep path to the gnomes), 36 U (the tree), 44 W (the fire escape) and the umbrella flight ("you stay firmly on the ground"). In the persontrap you can't climb the vine with a rock in your arms (and Hans won't pull you out with one): drop it, and it comes up on the end of the vine after you. The vine bridge (33 S) is closed to a rock too. `FLEE` with a rock can pick a closed way, and then you stay put.

**West Wind (new).** At the Edge of World (17), a corked quart bottle is wedged in the glowing grid just below the edge, out of reach ("your fingers brush the cork"). Hook it with the umbrella's crook handle (`GET BOTTLE WITH UMBRELLA`, `HOOK BOTTLE`, or `USE UMBRELLA ON BOTTLE`). `UNCORK BOTTLE` and take out the message (the creator's note to self: "TODO: finish this bit"). Then at Grasslands Near Palace (21), `UNCORK BOTTLE` fills it with gale, and `CORK BOTTLE` keeps it. A west wind blows from the west, as the palace gale does.

- Uncorked in the milder grasslands (19, 20), it gets only "a pint of mild breeze, not nearly westerly enough." Uncorking a full bottle lets the wind out.
- Clues: the bottle in the room text, the crook handle, and the umbrella's otherwise single use.
- Deliberately not in the wizard's shack, and not labeled: that made it too easy.
- Remake: done (`tests/wind.cmds`), 12 points for corking the full bottle.
  - The bottle shows in the Edge of World's room text while it's wedged, and `GET ALL` skips it. Reaching for it: "Your fingers brush the cork... What you need is a longer arm, preferably with a hook on the end." The umbrella's description now mentions the crook of its handle.
  - Hooking it: `GET BOTTLE WITH UMBRELLA` (also HOOK, FISH, REACH or GRAB ... WITH), `HOOK BOTTLE` while you carry the umbrella, or `USE UMBRELLA ON BOTTLE`. An open umbrella is closed first. Anything else "doesn't reach".
  - `UNCORK BOTTLE` (or OPEN, or PULL CORK); `CORK BOTTLE` (or CLOSE). The message is stuck in the neck: you can't read it or take it out until the bottle is uncorked, and it can go back in. Nothing else fits through the neck.
  - In the gale, an uncorked empty bottle fills (as you uncork it, or on the turn you take the message out); the message in the neck keeps the wind out, and a gale calmed by Nilrem's chant gives nothing. The milder grasslands (19, 20) give only a pint of breeze.
  - Left uncorked away from the gale, the wind escapes "with a rude noise". Uncorking a full bottle anywhere else lets it out (WHOOSH); you can go back and refill it.
  - The West Wind is a thing in the bottle (you can examine it), and checks off "1 qt. West Wind" in `goals`.
  - `DOWN` at the Edge of World: "you'd rather not".

**Heart of Ice (new).** Buy the charm while the store is Charmz-R-Us (10; the McSlop mini-game covers the shortfall). On the ship, the corridor's viewport shows a snowy peak far below. In the transporter room, `SAY "BEAM ME TO THE MOUNTAIN"` (Scotty: "Aye, sir"). On the Mountain Top (50), a lovelorn Abominable Snowman sits whose heart has frozen over, which echoes the Baroness's long wait. `GIVE CHARM TO SNOWMAN`: newly charming, he sets off to find a lady snowman and leaves you his Heart of Ice ("I won't be needing it"). Ride the ice slide down to the hills (41).

- The original probably meant the charm as a red herring; this use is better.
- Clues: the ship in orbit seen from the summit, and the summit seen from the ship. The snowman's sighing. The charm's "good luck token" description.
- Decided: the heart never melts ("ask anyone who's been dumped").
- Remake: done. The viewport, Scotty's hint ("I could put ye down on top of it, sir, if ye asked"), beaming to the mountain (5 points; `SAY "BEAM ME TO THE MOUNTAIN"`, or anything asking for the mountain, peak or summit) and the ice slide are in `tests/tribe.cmds`. The snowman and the charm are in `tests/ember.cmds`:
  - The snowman's lady is Yvette, on the next peak over, who said he had "all the charm of a glacier" and left with a polar bear. Asking him about his heart, Yvette or charm says so; that's the clue to the charm.
  - `GIVE CHARM TO SNOWMAN`: 15 points. He hands over the Heart of Ice ("Where I'm going, I'll want a warmer one") and leaves down the ice slide.
  - Before that, the heart can be examined in his chest, but `GET HEART` refuses. Any other gift is handed back; the ember (or the box holding it) alarms him.
  - The money: besides the McSlop mini-game (Mini Micro only), `CHEAT [N]` gives N gold pieces (default 20) for testing. It's switched off by setting `cheatsEnabled` to false in `game.ms`.

**Navel Lint (new), with the persontrap and the vine.**

1. From Jungle Path (33), go `EAST` into the persontrap (34). `SEARCH` finds the vine.
2. `THROW VINE` (or `LASSO ROOT`) to climb out. It works on the 10th try, every time: the puzzle is raw perseverance, very Infocom. The results come from a preset list, not random. The first hints gently to try again ("You miss by a mile. This looks like a skill that needs practice."); the rest vary between encouraging ("You're clearly getting better.") and less so ("That one was worse. Perhaps it's hopeless after all."). `AGAIN` (`G`) works. If Hans is at the rim, `THROW VINE TO HANS` works the first time ("Ach, for a zombie you are heavy").
3. Back at 33, `PUT VINE ACROSS SLOWSAND` (or `THROW VINE OVER SLOWSAND`) opens south to Jungle Path (35), whose text already shows the vine bridge. Then `WEST` to the Base of Tree Cave (36), and `UP` into the tree (37).
4. From the limb, `DROP SANDWICH THROUGH HOLE` (or `DROP SANDWICH IN HOLE`). The dragon wolfs it down, falls into a food coma and rolls onto its back. Then `JUMP THROUGH HOLE` (or `JUMP`) into the den (38) and `GET LINT`. Out the cave mouth to the south (36). (`DOWN` from the limb climbs back down the tree; once the dragon sleeps, you can also just walk in at 36 N.)

- Jumping in without the sandwich is fatal: the dragon wakes "slavering as it looks at you hungrily".
- Clues: "snoozing lightly" from the tree, and the slavering. The sandwich's sad description. The note itself (navel lint means getting at the dragon's belly).
- Remake: done (`tests/lint.cmds`): 8 points for climbing out of the persontrap, 7 for the vine bridge, 15 for the lint.
  - The persontrap's text now mentions the dead leaves (search them for the vine) and the root up at the rim. Climbing the walls slides you back down.
  - `THROW VINE`, `THROW VINE AT ROOT`, `THROW VINE UP`, `LASSO ROOT` and `USE VINE ON ROOT` all count as tries; the ninth miss is "You can almost feel it now. Almost." `THROW VINE TO HANS` works the first time. If Hans was following you, he stops at the rim ("I had a feeling about zat spot"), the room text says he's peering down, and calling to him (`HANS, HELP`, `SHOUT`) gets "Trow me ze end of somesing, und I pull you out!"
  - Whatever you dropped in the persontrap comes up after you on the vine, so nothing is lost down there. After that, 33 E won't let you fall in again.
  - The bridge: `PUT VINE ACROSS SLOWSAND`, `THROW VINE OVER SLOWSAND`, `TIE VINE TO TREE`, `LASSO TREE`, `BRIDGE SLOWSAND WITH VINE`, or just `THROW VINE` at 33. Before that, 33 S wades into the slowsand and back out ("You'll need some sort of bridge"). Once tied, the vine can't be taken back.
  - Anything else dropped or thrown through the hole lands in the den (the dragon sniffs at it); `GIVE SANDWICH TO DRAGON` and `FEED DRAGON` work from the limb. Entering the den awake, through the hole or at 36 N, is fatal. Asleep, the dragon can be tickled ("giggles in its sleep"), not woken. `GET LINT` (or `GET LINT FROM DRAGON`, `PICK LINT`).
  - If the ember burns the sandwich before the dragon eats it, `goals` says you've missed your chance.

### Act 4: the ending

New in the remake; never written in the original.

**Resurrection.** The wizard comes back once all eight ingredients are in his shack. He really did go *fission*, not fishing: he comes home with a glowing isotope rod and other fission by-products, and is very pleased with himself. Being absent-minded, he's forgotten the whole thing, so `SHOW NOTE TO WIZARD` reminds him. He brews the ingredients, and you're a living man: "Congratulations!" and your score (at most 300 by then), the false ending. You're still at the prompt, and the townspeople congratulate you.

- Remake: done (`tests/resurrection.cmds`, which plays the whole game so far, from the dungeon to the false ending):
  - The ingredients count as in the shack when they're on its floor, carried, or inside something either way (the Desire in the flask, the ember in the box). The wizard comes home at the end of the first turn you're there with all eight, once Gnolan has done your flesh: singed, eyebrowless, demon-free, with his isotope rod (scenery; "Not without lead gloves"). Bringing the ember to the shack is worth 10 points, whenever it happens.
  - He doesn't remember you ("It'll come to me... if they're written down"). Asked about the resurrection, the plan or your body, he's sure he wrote it down somewhere; about the note, he never reads his notes; about fission, the rod or uranium, he tells a fishing story.
  - `SHOW NOTE TO WIZARD` (also `GIVE`, `HAND`, `READ NOTE TO WIZARD`, `SHOW WIZARD THE NOTE`): you must be holding it ("You'll have to pick up the note first"). Without your skin on, he won't ("I can't resurrect raw meat"); with an ingredient missing, "I said eight, and I meant eight." Otherwise he brews them all (they're gone; the flask, bottle, box and glasses stay with you), you drink, and you're alive: 30 points, "*** Congratulations! ***", and your score and turns. Hans, if he's there, says "Ach, now you are a real boy!"
  - If the ember burnt the note, asking him about the resurrection, the plan or the note brings it back to him anyway, so you can't get stuck.
  - Afterwards: `goals` says "What more could you want?"; `DIAGNOSE` says you're alive; the wizard says "Still alive?  Good, good."  Each townsperson (the bartender, Ron, Ian, the proprietor, the evangelist, Buff) welcomes you back the first time you meet; the bartender's first beer is on the house (after that, one gold piece). Cliff no longer cares what you wear. Drinking a beer now says what it's like alive (and as a zombie, it stays in but tastes of nothing).

**Remember who you were.** Once you're alive, talking to Cliff starts his quiz. He has the Baroness's orders to admit her knight and no one else, but anyone could claim to be the knight. He asks three questions:

1. "What was the lady's name?" Constance: the brooch's inscription. Examine it at the start of the game, or ask whoever bought it about it and they show it to you briefly.
2. "What did the knight call his horse?" Biscuit: once you're alive, examining the statuette on the wizard's bookcase brings the memory back in full.
3. "What did she give you to remember her by?" The brooch (or broach, sun, pin, jewel). Cliff: "Still got it, have you?" and an awkward pause. It sets up the Gift of the Magi exchange. (It used to be the end of the verse, which is now saved for waking the Baroness.)

A wrong answer: "Hmm. No. Come back when you've remembered yourself." Go and jog your memory, then talk to him again; there's no limit on tries. Pass, and Cliff cries "Sir Ossian!", the first time the game uses your name, and hands over the steel key (with a word about his back pay): 50 points. The bathroom mirror then shows "Sir Ossian, more or less."

- Why this is a real puzzle: your brain came from Brainz-R-Us, so you don't know the answers either, and the clues are scattered over the whole game, some of them seen in the very first room.
- Remake: done (the end of `tests/resurrection.cmds`; the skeleton-era clues in `tests/talk.cmds`):
  - **The brooch**: its description includes the worn inscription "...ever yours, C-nst--ce." (also `READ BROOCH`). Whoever buys it keeps it (the library's `buy` now moves a sold thing into the buyer); ask that buyer (the bartender, wizard, Ian or the proprietor) about the brooch and they hold it up for you to read, but won't give it back; anyone else says "Brooch?  What brooch?"  Once you're alive, the inscription adds "Constance.  Her name was Constance."
  - **The verse**: the dungeon wall (scenery) shows scratches under the grime; `READ`, `CLEAN`, `RUB` or `SEARCH` the wall (bare `SEARCH` there too), or examine the scratches or verse, rubs the grime away and shows the verse. Once you're alive, you remember writing it.
  - **The statuette**: once you're alive, it names Biscuit.
  - **Cliff**: before you're alive, asked about the knight or orders he says the Baroness told him to let her knight in and nobody else; about the door or key, he pats a pocket. Once you're alive, anything you say to him starts the quiz (an introduction, then the first question). Answers come by `SAY`, `ANSWER`/`REPLY` (with or without "to Cliff"), `ASK`/`TELL` him, or bare ("constance", "a gold brooch"): while he waits for an answer, anything you say to him is your answer. Constance; Biscuit (or biscuits); the brooch (or broach, sun, pin, jewel). A wrong answer: "Hmm.  No." and the quiz stops; leaving the gate stops it too. Then anything you say to him (TALK TO CLIFF, "Cliff, hello", "Cliff, give me the key", ASK CLIFF ABOUT or FOR anything, SAY or ANSWER anything) resumes it from the same question ("Where were we?"); if what you said answers that question, he takes it. Passing: "Sir Ossian!", the steel key, 50 points (`scoring` key "quiz"). Afterwards he points you to the steel door, and `goals` says "You are Sir Ossian, a living knight again."
  - **The steel door**: between the Guard Room (north) and the Castle Hall (south), locked with the steel key from either side (the skeleton key doesn't fit). ("Open door" in the Guard Room prefers the unlocked west door.)
  - **The mirror** in the bathroom (`LOOK IN MIRROR`) shows a skull, a zombie, someone vaguely human (with skin), a living man, and, after the quiz, Sir Ossian, more or less. Without a mirror, `EXAMINE ME` says what you can see by looking down (under whatever you're wearing): bones, raw flesh, somebody else's skin, a living body, Sir Ossian's arms and legs, the spikes in the pit, or just the suit. With one in the room (including the hotel's ceiling), it says what the mirror shows.
  - Also: the grate's message no longer calls you bony once you have flesh.

**The inner castle and the Baroness.** Once you pass the quiz, Cliff lets you through the castle gate (south from the Castle Gate) into the Castle Courtyard (56), and on to the Castle Hall (57). South of the hall, the steel door leads to the Guard Room (Cliff's steel key unlocks it), so you can rescue Hans from the dungeon now if you left him there. East is the Mechanical Room (58): a horrendously complicated-looking contraption of dials, switches, gauges, pipes and levers around a vault door with no handle, and a brass plate of instructions in German. None of the controls does anything (they're red herrings: play with them long enough and a fish appears on a display, then turns red, then the narrator says so). Hans says "Oh ya, ve yust do zis" and opens the vault; if he isn't with you, the German is the clue to go and fetch him. South of the vault is the Sleep Chamber (59), where Constance lies in her enchanted sleep. Say the promise and she wakes; then comes the Gift of the Magi exchange: each gave up the other's token, and the ending says what matters more. 50 points and the real ending.

- Remake: done up to the sleeping Baroness (the end of `tests/resurrection.cmds`):
  - Cliff blocks the castle gate (`castleGateway`; also `ENTER CASTLE`, `OPEN GATE`): before you're alive, "Castle's closed"; after, "Not so fast... You're not him, are you?", a nudge toward the quiz. Passing it, he stands aside.
  - The controls (`contraption`, and its parts: dials, switches, levers, buttons, gauges, pipes, the display) answer TURN, FLIP, PULL, PUSH, PRESS, TAP, USE, PLAY WITH, FIDDLE WITH and more, each with two messages in turn; FIDDLE WITH CONTROLS works through the parts. The 6th fiddle puts a green fish on the display, the 10th turns it red, the 14th brings the narrator: "the display is now, quite literally, showing a red herring." Examining the display shows its state.
  - The vault door can't be opened, unlocked, pushed or knocked open by you. The turn Hans arrives in the Mechanical Room with you, he reads the plate (a Vaultendoorenöpenenmachine; "Ve had vun just like it at home"), then waits. Say almost anything to him about the door (or the vault, lock, machine, mechanism, controls, instructions, opening it, helping...; `vault.isAsked`), and "Oh ya, ve yust do zis," he opens it with a secret knock. The plate, the labels and Hans's word are faux German in the Blinkenlights tradition (GEFINGERPOKEN, LOOKENPEEPERS, BLINKENLICHTEN): readable by anyone, so the accent points to Hans, and no help, since its instructions end "DER REST IST OBVIOUS." It never says the controls do nothing, only to keep your hands off them. No points.
  - The Baroness: first sight describes her (38 now, and for thirty years); talking, waking, shaking: she sleeps on; `KISS BARONESS`: "Dude!..."; `GET BARONESS`: "Better not."
  - The headboard (scenery; `EXAMINE` or `READ`) shows her answer to your verse, and adds that she's answering you if you've read the dungeon wall, or that it reads like an answer to something if you haven't.
- Remake: the ending is done (`ending` in `game.ms`; text in `strings.txt`, keys `ending...`). In the Sleep Chamber, anything with "once a knight" or "forever your knight" (or `RECITE VERSE`, once you've read the dungeon wall) wakes her: "You're late." The scene that follows is interactive but not a puzzle:
  - The script's steps, one a turn: the brooch ("Where's my brooch?"), Biscuit (her confession), what it means (Hans blows his nose, if he's there), and the close. Anything we don't recognize, waiting included, plays the next step not yet played.
  - Mention the brooch or Biscuit first and that step plays then, in another version. What it means waits for both.
  - Side topics get one answer each, and the script holds for that turn: a kiss, marriage, love, Hans, Cliff and his pay, her father, the verse, the wizard, being dead, being late, her age, hello, and giving her things. The second time counts as unrecognized.
  - Leaving (any direction, `FLEE`, "let's go", or beaming up) skips to the close, still for the full 50 points.
  - Then "THE END", 50 points, the final score, and restore, restart or quit.

- `KISS BARONESS` while she's asleep (the cliché most players will try) gets the narrator: "Dude! You don't kiss somebody while they're sleeping. Ever heard of 'consent'?"
- You don't get the statuette back: that's the point of the exchange.

## Engine design

The engine is a data-driven sentence parser over a small world model, with every line of prose kept on disk and loaded only when it is printed. Line numbers below refer to `PARSER9.TXT`.

### Parser (lines 200–1550)

1. **Normalise** (400): commas and periods become `AND`, extra spaces collapse. One input line can hold several commands: `GET KEY. GO WEST`.
2. **Classify words** (300): each word is looked up in the vocabulary, then the object names, then the character names.
3. **Parse a clause** (1040–1130): verb, then direct object, then an optional preposition and indirect object. If no preposition follows the object, it scans ahead for one later in the clause.
4. **Resolve** : `IT` means the last object mentioned; `G` or `AGAIN` repeats the last command; a missing object prompts (`GET WHAT?`, `GIVE BROOCH TO WHOM?`).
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

Finishing the game means writing about 140 more points of puzzles, the real ending, and fixing the loose ends below.

A rough points budget for the 38 unassigned points before the resurrection (proposed, not final; assigned now: the bed rock's 10, the tribe's E = mc² 10, 5 for beaming to the mountain, 15 for the Heart of Ice, 12 for the West Wind, 8 for the persontrap, 7 for the vine bridge, 15 for the Navel Lint, 14 for Desire, 10 for delivering the ember and 30 for the resurrection itself): McSlop earnings 5, and about 33 for smaller awards. The ending's 100: 50 for passing Cliff's quiz, 50 for finishing the game.

### Unwritten content

Designed (see the Walkthrough), not yet coded:

- [x] **Memories and Cliff's quiz**: the brooch inscription (and buyers showing it), the dungeon wall verse, the statuette's memory, the mirror, the quiz, the steel key. (See Act 4.)

- [x] **The ending**: the inner castle, the contraption, Hans opening the vault, the sleeping Baroness with the kiss joke, how she wakes, the reunion, the Gift of the Magi exchange. (See Act 4.)

Still to design:

- [x] **The ending's text**: how she wakes (the promise), the reunion and the closing words. (The contraption is done: see Act 4.)
- [x] **Hans can't be lost** (WAIT and FOLLOW are done; see Act 1). He's needed for the final puzzle, so he must never be lost for good: see The ending for the transporter (done), umbrella (done), pit (done) and persontrap (done).
- [ ] **Hans' role along the way**: now distracting Cliff and pulling you out of the persontrap, both optional shortcuts. Buff's McSlop mini-game is now needed (for the charm money). The beer still has no use.
- [ ] **THROW/CAST** handler (26000) stops in a mangled line 26020.

### Missing clues

Places where the player must guess or die to learn what to do next, from the Walkthrough.

- [ ] **The goal.** Nothing says you want your body back, or that a wizard could help. Fix in the intro, and in bartender gossip about the wizard in the palace (gossip done; intro not).
- [ ] **The gate guard.** No warning before the first fatal meeting.
- [x] **Nilrem's chant.** He walks to the palace only once; let him set out again when you return to the tavern.
- [x] **The wizard's plan.** He gives no instructions. He should ask for a brain first, then send you to Gnolan, then mention skin.
- [x] **Sending you to Gnolan.** The wizard should name Gnolan, say the guards love gadgets, and say "Tell Gnolan I sent you", since saying WIZARD in the shaft is the trigger.
- [x] **Sending you back for the note.** Gnolan should send you back to the wizard's shack when your flesh is done.
- [x] **One-chance traps.** The gnome guards' two-turn window with the only Veg-O-Matic (hinted: "for the moment"); leaving the shaft before your flesh is done (warned, and blocked once Gnolan begins). Either way, saying the wizard sent you now gets you in, if you've paid.
- [x] **The ember as the flame.** Decided: no further clue needed. The note allows "some substitution", the ember is "HOT", and `goals` checks off the flame once you hold it.
- [x] **The umbrella flight.** Decided: the "beach umbrella" line in room 21 is hint enough. (Plus "The wind gives it an experimental tug" if you open it in room 20. No more than that.)
- [x] **The serpent.** No warning before entering the Dead End. Now the narrow path has the hissing, and a blinded monkey.
- [x] **The hotel couple.** No warning before they arrive. Now there are footsteps and a giggle in the hall the turn you arrive.
- [x] **The resurrection.** Decided: no clue needed. The note says "I'll need", and the shack is the only place to look for the wizard.
- [ ] **The steel door after the false ending.** Something must nudge the player to talk to Cliff again; the townspeople's congratulations could mention that Cliff has been asking after the knight. (Partly done: trying the castle gate once you're alive, Cliff asks whether you're the Baroness's knight.)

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
- Decided: keep the instant deaths, and add `SAVE`, `RESTORE` and `RESTART`; after a death the game offers to restore the last save, restart, or quit. (Done.) The one-prayer limit turned out not to be a trap (see the Healing Elixir).
- Decided: the Baroness was 18 during the courtship and is 38 now (20 years waiting, then the ageless sleep).
- Decided: Hans reported to the wrong barony, and Cliff obligingly locked him up.
- Decided: the names (Sir Ossian, Constance, Biscuit the horse) and the verse; see Backstory.
- Decided: Gnolan and the captain won't buy the brooch (they deal in gadgets, not jewelry), so whoever has it can always show it to you.
- Decided: the wizard went *fission*, not fishing, and comes home with a glowing isotope rod; opening the contraption wakes the Baroness (no kiss); you never get the statuette back; Act 4 is 50 points for Cliff's quiz and 50 for finishing.
- How much of the 1980s humour (the hotel scene, "male chauvinist swine") to keep as-is?
