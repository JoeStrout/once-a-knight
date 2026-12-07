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
  subgraph ingredients["Resurrection ingredients (dashed = not yet written)"]
    i1["Healing Elixir<br/><small>pray in the pit</small>"]
    i2["Heart of Ice<br/><small>Mountain Top?</small>"]
    i3["Ember, for the flame<br/><small>volcano, in the box</small>"]
    i4["Bedrock<br/><small>source unknown</small>"]
    i5["West Wind<br/><small>the palace gale?</small>"]
    i6["Desire<br/><small>hide in the hotel</small>"]
    i7["Poison Saliva<br/><small>serpent + glasses</small>"]
    i8["Dragon navel lint<br/><small>Dragon's Den</small>"]
  end
  ingredients --> res["Resurrection: false ending<br/><small>at most 300 points</small>"]
  res --> door["The steel door<br/><small>Hans and the contraption</small>"]
  door --> baroness["Wake the Baroness<br/><small>+100, the real ending</small>"]
  classDef todo stroke-dasharray: 4 4
  class i2,i4,i5,i8,res,door,baroness todo
```

The note allows substitutions: the fiery ember stands in for "Flame 560 deg.", since the store's flame is only guaranteed past 200 degrees. Gathering the ember needs its own chain: the communicator, then the ship's suit and box, then the umbrella flight to the volcano.

### Backstory (new in the remake)

The original never said why the knight is in the dungeon. Decided:

- Fifty years ago the knight fell in love with the old Baron's daughter, then 18, and the Baron threw him into the dungeon. She got the wizard, a young man then, to cast a spell that would wake the knight in 50 years, whatever state he was in.
- The knight died in the dungeon long before the spell came due. Twenty years on, the Baron died of natural causes and his daughter became the Baroness. She asked the wizard to undo the spell, and he couldn't. So he put her into a deep, ageless sleep behind the castle's locked steel door, to wait for her knight.
- The wizard has since forgotten all of it, and the townspeople never knew. To them the castle has stood empty for 30 years, since the old Baron died and the new Baroness disappeared.
- The gate guard is Cliff. Asked about him, townsfolk say "Oh, that's Cliff. He just keeps showing up for work." With the right prompting, Cliff mentions the back pay he's going to collect someday.
- Hans is in the dungeon by mistake. He was meant to report for punishment (the speeding ticket) to the next barony over, but showed up here instead, and Cliff, being an obliging sort, shrugged and tossed him in the dungeon.
- The broach is a nod to *The Gift of the Magi*. It was her token of love to the knight, and his most treasured possession in the dungeon; he has to pawn it to be rebuilt. She, in turn, gave up a token of his to be reunited with him: a small bronze statuette of his warhorse. She paid the wizard with it for the sleep spell, and he decided it made a good bookend for his shelf. It's in the Wizard's Shack, not listed; you spot it by examining the bookcase. (Done, as scenery the wizard won't let you take; once you have your brain, examining it stirs a memory.) The moral: tokens of love matter less than deeds, and being together.

Details already in the game that fit:

- The guard kills any skeleton on sight. Suggestion: it's the old Baron's standing order (he learned of the spell), and nobody ever cancelled it.
- The steel door in the Guard Room is "locked for some unfathomable reason". It leads to the Baroness.
- The gold broach "looking very out of place" in the dungeon trash: her token, which the player has to sell for the brain money.
- The dungeon's budget cutbacks: nobody has paid for anything in 30 years.

### The ending (new in the remake)

- **False ending.** When the resurrection makes you a living man, the game prints "Congratulations!" and your score (at most 300 by then), but doesn't end: you're still at the prompt. You can walk around, and the townspeople congratulate you and welcome you back. The player has to realize the game isn't really over.
- **Real ending.** The locked steel door is the last puzzle. Get through it and wake the Baroness, now 38 (she was 18 when they met): 100 points and the real ending.
- **Hans solves it.** Past the steel door is a horrendously complicated-looking contraption, a piece of German engineering with its instructions in German. Hans says "Oh ya, ve yust do zis" and solves it instantly. The German is the clue to go and fetch Hans if he isn't with you. So you need Hans at the end: either let him follow you the whole game, or leave him somewhere with WAIT and fetch him with FOLLOW.
- **Hans can never be lost for good.** Where the player goes somewhere Hans can't follow, he's waiting afterwards:
  - **The transporter:** Hans is left behind when you beam up to the ship, and is there when you beam back down.
  - **The umbrella flight:** only you hold the open umbrella, so only you are blown into the volcano. Hans stays in the grasslands; find him there when you get back to town.
  - **The spike pit:** Hans falls in too, but somehow avoids the spikes; he's trapped with you. When you pray, Mercury saves him as well.
  - **The persontrap:** Hans senses it and lags behind.
- **The broach pays off** with the Gift of the Magi exchange: each gave up the other's token, and the ending says what matters more.
- So everything before the resurrection is worth at most 300 points, and the final puzzle the last 100.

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
| 1 | Hans | Dungeon (chained) | Fellow prisoner in jail for a speeding ticket (in the wrong barony); German-accented comic sidekick who follows you once freed, and solves the final puzzle |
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

## Walkthrough

The game runs in three acts: escape as a skeleton, get rebuilt into a zombie, then gather the ingredients for resurrection. Each step gives the commands and points (126 of the 400 are coded), how a player could work it out without trying random things, what's missing, and where the remake stands. Spoilers throughout.

### Act 1: the skeleton

**1. Get out of the dungeon.** `SEARCH TRASH` finds the broach. Go `WEST` through the grate, then `WEST` to the shack for the key, robe and toothbrush. Come back and `UNLOCK DOOR`.

- Clues: the dungeon text points out the grate and the filthy floor. The door is plainly locked, and the shack's key is a "skeleton key". In the original, `LOOK` found the grate as a secret door; in the remake it's in plain sight.
- Remake: done.

**2. Free Hans (5 points, when he reaches West of Castle with you).** `FREE HANS` with the key, then `NORTH`, `WEST` into the bathroom and `WEST` out of the missing window. Hans follows.

- Clues: the shackles have keyholes. Hans complains that the grate is too small for him, which sends you looking for another way out, and the guard room's door says "comfort station".
- Missing: a reason to bother. Hans does nothing useful later.
- Remake: done.

**3. Get past the gate guard (15 points on first reaching the gate).** `WEAR ROBE` and `WEAR GAUNTLETS` before going north from West of Castle.

- Clues: you learn by dying. The death message names what gave you away: your skeletal form without the robe, your bony hands without the gauntlets. The robe has a hood.
- Missing: any warning before the first death. From West of Castle you could see the guard eyeing everything that comes up the road, or the first meeting could just send you fleeing.
- Remake: done: WEAR and REMOVE, and the guard, who kills you with the original's text (no zombie-flesh case yet).

**4. Raise money.** `SELL BROACH` to the bartender, Ian, the proprietor (or later the wizard, captain or Gnolan) for 45 gold pieces.

- Clues: the broach is plainly valuable (gold and a ruby), and the first thing you try to buy fails for lack of money.
- Missing: a warning about the tight budget. The brain (19), the Veg-O-Matic (15) and the skin (9) cost 43, leaving 2 spare for beer or the evangelist's hints. Buying the charm (10) or the store flame (7) makes the game unwinnable.
- Remake: done.

### Act 2: rebuilding

**5. Decide to see the wizard.** Nothing to type: this is the player realizing where to go.

- Clues: In Town says there's a magnificent palace to the west "but you wouldn't be interested in that". The grasslands get windier toward it. In the remake, Nilrem says he's off to see a wizard.
- Missing: a goal. Nothing says you want to be alive again, or that anyone could help. The intro could end with a wish to get your body back, and the bartender could gossip about a wizard in the palace who can fix anything, if you can get through the wind.
- Remake: Nilrem's line, and the bartender's gossip (`ASK BARTENDER ABOUT WIZARD`, or about the wind, the palace or Nilrem): the wizard in the palace can fix anything (the townspeople all believe in the palace), his people have magic words for the wind, and Nilrem claims to know them. The intro still states no goal.

**6. Calm the gale (8 points on reaching the wizard).** Go into the tavern while Nilrem is there; about four turns later he walks off west. Follow him to Grasslands Near Palace and watch him chant. Then `SAY "FRIPPIN ON THE JIM JAM"`, `SAY "FOOTEN ON THE WAZZA"`, and go `WEST` at once.

- Clues: the wind blows you back to town if you try without the chant. Nilrem's walk announces itself ("Nilrem is heading towards the palace to the west"). "The wind picks up again" shows that the calm is brief.
- Missing: a second chance. Nilrem walks only once, the first time you see him; miss it and nothing teaches the chant. He could set out again whenever you come into the tavern, or the ladies could quote it.
- Remake: done, with the second chance: Nilrem spends ten turns at the wizard's, walks back to the tavern, and sets out again the next time you find him there. The wizard also recites the chant if asked about the wind. The 8 points come once (the original repeated them).

**7. Get a brain (12 points).** Leave and re-enter the -R-Us store until it is Brainz-R-Us. `BUY BRAIN` (19), then `GIVE BRAIN TO WIZARD`.

- Clues: the store's name changes in the uptown description as you pass. In the remake, the proprietor says to step outside and come back for new stock.
- Missing: any reason to buy a brain. The wizard's only reply in the original is "Yes, isn't it?" to `HELLO`. He should lay out the plan one step at a time, in keeping with his absent-mindedness: a brain first ("can't do a thing with someone thinking through an empty skull"), and where to get one.
- Remake: done. The wizard's "Yes, isn't it?" to HELLO is kept, but then he notices you and asks for a brain (and says where to get one). Giving it uses the original's text and 12 points.

**8. Get past the gnome guards (10 points).** `BUY VEG-O-MATIC` from Ron (15). Go to the Cave Entrance (from the castle gate: `EAST`, `EAST`, `UP`). `GIVE VEG-O-MATIC TO CAPTAIN`, then go `EAST` on the very next turn.

- Clues: the cave entrance rings with machinery and odd contraptions. The guards turn down any other gift "with a very bored expression". Ron pitches the gadget.
- Missing: why go to the cave at all. After the brain, the wizard should send you to his friend Gnolan, the gnome inventor in the mountain, and mention that the guards can't resist a gadget.
- Trap: the guards play with the Veg-O-Matic for two turns, then pocket it, and Ron has only one. You can't get back into the shaft later either. Miss the window and the game is unwinnable.
- Remake: done. The captain and the second guard block the way east until you give either of them the Veg-O-Matic; anything else gets the bored refusal. The trap is kept (two turns, then they pocket it), but the gift's text now says "For the moment, they have eyes for nothing else." 10 points, once.

**9. Regrow flesh (25 points).** In the Gnome Shaft, say anything with WIZARD in it (`SAY "THE WIZARD SENT ME"`). `REMOVE ROBE` when Gnolan asks, then wait about eight turns.

- Clues: Gnolan's "Very busy today; come back tomorrow" repeats each turn until you name-drop. He asks plainly for the robe to come off.
- Missing: the name to drop. The wizard should say "Tell Gnolan I sent you."
- Side effects: the wizard and Nilrem leave the shack and the note appears there. Put the robe back on before the gate: the guard reacts to zombie flesh too.
- Remake: done, with the original's text and turn count (about ten turns from the name-drop). Gnolan wants anything off your bones, robe, gauntlets or skin, and names it. Two traps softened: once he has begun, he won't let you leave until he's done; before that, your first try to leave warns you the guards won't let you back in. He finishes by sending you to the wizard. The wizard, Nilrem and the demon vanish, the note appears, and the shack's bottles, books and statuette are still not to be taken ("wizards have a way of noticing"). The gate guard now gasps at your flesh.

**10. Put on skin.** At Skinz-R-Us, `BUY SKIN` (9), then `WEAR SKIN` once your flesh is back: "zombie status".

- Clues: worn too early, the skin "hangs loosely on your frame... you're just skin and bones!"
- Missing: a reason to buy it. This belongs in the wizard's plan too. (Done: he mentions skin after Gnolan.)
- Remake: done. Worn too early, it hangs loose (and Gnolan asks you to take it off); after your flesh is back it seals on for good and leaves your inventory.

**11. Read the note.** Go back to the Wizard's Shack and `READ NOTE`: the wizard has "gone fission" and lists eight ingredients for the resurrection.

- Missing: anything sending you back. Gnolan could finish with "Off you go; the wizard will want to see how you turned out."
- Remake: done, with that line. READ NOTE (or examine it) gives the original's text.

### Act 3: the ingredients

The note's list is the guide from here on. Four ingredients are coded; the elixir comes first in practice, because the path it opens leads to the communicator.

**Healing Elixir (15 points).** From Fork in Path, go `EAST`, then `SOUTHEAST` into the spike pit. `PRAY`: Mercury heals you, hands you the elixir, and sets you on a new path east (55), which opens the jungle.

- Clues: you're impaled with no way out, and `DIAGNOSE` says you're in pretty bad shape. The evangelist's first paid hint is "Only pray when you're very, very hurt."
- Not a trap after all: praying anywhere else first gets Mercury's scolding ("don't bug us any more"), and after that only the pit gets an answer, but the pit prayer is always answered (`PARSER9.TXT` 18505).
- Remake: done (`tests/pit.cmds`). `PRAY` works anywhere, as above; `DIAGNOSE` (or `STATUS`) gives the "pretty bad shape" clue in the pit and your state elsewhere. Hans tumbles in after you and Mercury saves him too. The elixir can't be drunk ("Best to save it"), and it's the first item checked off in `goals`. Praying to the programmer or Infocom gives its own not-much-help reply, fixing the original's fall-through.

**Flame 560 deg., via the ember (12 + 10 points).** The longest chain:

1. In the Tribal Village (east of Another Fork), `READ TREE` shows equations ending in "E = ?". `SAY "E = MC^2"`. While the tribe argues, `GET ORNAMENT` (it becomes the communicator), then leave within about nine turns or be adopted for life.
2. `OPEN COMMUNICATOR` (a Scottish voice says "Aye, sir"), then `SAY "BEAM ME UP SCOTTY"`: 12 points the first time. In the ship's locker, `GET SUIT` and `GET BOX`. `NORTH` on the transporter platform beams you back to where you left from.
3. `WEAR SUIT`, `OPEN UMBRELLA`, and walk west from the windy grasslands (20) into the gale: it carries you to the volcano (10 points). Without the suit, you burn.
4. `PUT EMBER IN BOX`. Held bare without the suit, it kills you; with the suit, it burns your other belongings one by one.
5. `DOWN` into the magma, `WEST`, `WEST` to the steaming fissure in the hills.

- Clues: the chief speaks in equations, the warriors chant "Y = mx + b", and the tree asks "E = ?". Taking the ornament too early is fatal, which teaches the order. The voice from Scotland suggests Scotty. Grasslands Near Palace warns of being "blown over like a beach umbrella". The ember is "HOT"; the box is an inch-thick metal box.
- Missing: why the ember and not the store's flame. The store's is guaranteed only past 200 degrees, and the note allows "some substitution", but nothing says the ember counts. The umbrella flight is a long leap too. And buying the store flame costs money you can't spare.
- Remake: only the umbrella (it opens and closes).

**Poison Saliva (14 points).** `COVER EYES WITH GLASSES` (the tavern's shot glasses) before entering the Dead End (from Fork in Path: `SOUTH`, `SOUTHWEST`, `NORTHWEST`). The serpent spits into the glasses. Leave the next turn.

- Clues: covering your eyes with the robe or suit says "You're on the right track, though." Without cover, the serpent blinds you, and you can't move blind, so it bites you next turn: death teaches the spitting.
- Missing: a warning before the first visit, such as hissing heard from the narrow path, or a blinded animal stumbling past.
- Remake: the glasses exist; no serpent or `COVER`.

**Desire.** From the hills behind the hotel (44), go `WEST` up the fire escape into the hotel room, and `HIDE` on the very next turn. The couple come in, and Desire appears on the floor four or five turns after you arrived: `GET DESIRE` before it fades. Leave once they're snoring.

- Clues: the clerk's "no vacancy; try again in an hour or two" and the large bed. Not hiding is fatal.
- Missing: a warning before the couple arrives (footsteps and giggling in the hall), and the "flask" the note asks for.
- Remake: the room is reachable; no `HIDE` or scene.

**Heart of Ice, Bedrock, West Wind, Navel Lint.** Never written. Candidate sources are under Unwritten content.

**The ending.** Never written in the original. The remake's plan (a false ending at the resurrection, then the steel door and the Baroness) is under Story and progression.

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

- [ ] **Resurrection ending.** Who performs it (Gnolan? the wizard on his return from fishing?). What happens after is decided: the false ending, then the steel door and the Baroness (see Backstory and The ending).
- [ ] **The steel door and the Baroness.** How to open the door, what the complicated-looking puzzle behind it is (Hans solves it), how to wake her (a kiss? something left over from the ingredient hunt?), and whether you get the statuette back (the wizard won't part with it yet).
- [ ] **Heart of Ice** (ingredient 2). The icy Mountain Top (50) is the obvious source, but no exit leads into it.
- [ ] **1 lb. Bedrock** (ingredient 4). Candidates: the Edge of World's exposed underside, or the steaming fissure in the hills (42).
- [ ] **1 qt. West Wind** (ingredient 5). Presumably caught at the palace gale; no container or verb for it yet.
- [ ] **Navel Lint from a Green Dragon** (ingredient 8). Dragon's Den exists, the dragon has no behaviour.
- [ ] **Persontrap and vine.** Room 34 has no exits and room 33 has no south exit, so the slowsand bridge to the tree cave cannot be built yet.
- [ ] **Hans: WAIT and FOLLOW.** "Hans, wait" (or "tell Hans to wait") leaves him where he is; "Hans, follow me" brings him along again. He's needed for the final puzzle, so he must never be lost for good (see The ending for the transporter, umbrella, pit and persontrap).
- [ ] **Hans' role along the way** (he follows you but does nothing past the castle until the end), the caveman, Buff, the beer, sandwich, toothbrush and charm.
- [ ] **THROW/CAST** handler (26000) stops in a mangled line 26020.

### Missing clues

Places where the player must guess or die to learn what to do next, from the Walkthrough.

- [ ] **The goal.** Nothing says you want your body back, or that a wizard could help. Fix in the intro, and in bartender gossip about the wizard in the palace (gossip done; intro not).
- [ ] **The gate guard.** No warning before the first fatal meeting.
- [x] **Nilrem's chant.** He walks to the palace only once; let him set out again when you return to the tavern.
- [x] **The wizard's plan.** He gives no instructions. He should ask for a brain first, then send you to Gnolan, then mention skin.
- [x] **Sending you to Gnolan.** The wizard should name Gnolan, say the guards love gadgets, and say "Tell Gnolan I sent you", since saying WIZARD in the shaft is the trigger.
- [x] **Sending you back for the note.** Gnolan should send you back to the wizard's shack when your flesh is done.
- [ ] **One-chance traps.** The gnome guards' two-turn window with the only Veg-O-Matic (now hinted: "for the moment"); leaving the shaft before your flesh is done (now warned, and blocked once Gnolan begins); a budget with 2 gold to spare.
- [ ] **The ember as the flame.** Nothing says the ember can stand in for "Flame 560 deg."
- [ ] **The umbrella flight.** Only the "beach umbrella" line in room 21 hints at it.
- [ ] **The serpent.** No warning before entering the Dead End.
- [ ] **The hotel couple.** No warning before they arrive, and no flask for the Desire.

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
- How much of the 1980s humour (the hotel scene, "male chauvinist swine") to keep as-is?
