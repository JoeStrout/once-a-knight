# Playtest notes

Things found while playing that need fixing.  Check items off when fixed
(and add the command to a test walkthrough in `tests/`, so it stays fixed).

## How things get here

While playing `game.ms`, two kinds of entries go to `playtest-log.txt`
(not in git):

- every command the game fails to understand (`FAILED`), and
- any line you type starting with `*`, as a comment (`NOTE`), e.g.
  `* the guard should notice my bony hands`.  No game time passes.

Each line is `KIND | room | command | message or comment` (for a note,
the command is the last one typed before it).  Now and then, triage the
log into the sections below and delete the log.

ChatGPT's runs (`ai_play.py`) have their own log and review, in
`playtests/`.  Items marked (AI) come from its 150-turn run of
2026-12-23 (`20261223-090528-seed7`), each checked against the game.
It made three attempts, and got no further than 20 points: carried off
to the volcano, stuck in the pit, and then exploring the town with no
money when the turns ran out.

## Unknown verbs and phrasings

- [x] `free hans` (Dungeon, holding the key): "I don't know the word
      "free"."  The original game had FREE (verb 9): you need the
      key, then Hans becomes a character who follows you.
- [x] `use key on hans`: "I don't know the word "use"."  Probably worth
      a general USE X ON/WITH Y that turns into the right specific
      command (here, free Hans; on a door, unlock it).
- [x] `unlock hans`: "I don't understand that."  UNLOCK (and UNLOCK X
      WITH Y) should free Hans too.  More generally, a known verb on an
      object that's present but can't take it should say so, not "I
      don't understand that."

## Wrong or unhelpful responses

- [x] `get rat`: "You don't see any rat here," though the room
      description mentions one.  The rat should be an object you can
      refer to (examine, try to get), just not take.
- [x] `say hello` with Hans present: nothing.  Hans should react to you
      speaking.  The original (EFFECTS #6, line 14230) has his head snap
      up: "'Yumpin Yehosophat!' he says intelligently."
- [x] `north` through a closed but unlocked door: "The door is closed."
      Walking through a door that can simply be opened should open it
      automatically.

Fixed in the library: `use X on/with Y` (calls `Y.useWith(X)`); a known
verb on something present now says "That's not something you can
VERB."; `search`/`look in`/`dig in` reveal things hidden with
`obj.hide thing`; `obj.hear(said)` is called on everything in the room
when you speak; exits are unlisted by default (`salient = false`) and
open themselves when you walk through them (`autoOpen`).  In the game:
the trash, rat and shackles; Hans frees, talks and follows.

From the second playtest:

- [x] `exit`, `leave` with no direction (Ron Company, Umbrella Shop,
      Happy Hotel; also Tribal Village, Base of a Cliff, Hills,
      Foothills): "I don't understand that."  In a room with only
      one obvious exit, take it; otherwise ask "Which way?"
- [x] `shout look, a skeleton over there!` (Castle Gate): the parser
      splits at the comma, so the shout is "look" and the alarm never
      happens ("You don't see any look here.").  Perhaps don't split
      after SHOUT/YELL/SAY, as with quoted text.
- [x] `order fries` (McSlop): "I don't know the word "order"."  Make
      ORDER a synonym for BUY.
- [x] `speak to gnomes`: SPEAK TO already worked; the gnomes were
      missing.  Now they're there (`tests/gnomes.cmds`).
- [x] `hide under bed` (Happy Hotel): HIDE, GO/GET/LIE UNDER (or
      BENEATH) BED and the like now hide you (`tests/desire.cmds`).
- [x] `give coin to evangelist`: "I don't know what coin you mean."
      A singular "coin" or "gold piece" should mean 1 gold piece.
      `give 2 coins to X` fails the same way.
- [x] `pay 1 gold to evangelist`, `donate 2 gold to evangelist`: "You
      don't see any 1 gold here."  PAY and DONATE should take an amount
      the way GIVE does.

From ChatGPT's run:

- [x] `show brooch to hans` (AI): "That's not something you can show."
      Add SHOW X TO Y to the library: a `showTo` hook, answering by
      default from Y's topic for X, if any (so buyers and Cliff react
      to the brooch), else "Hans isn't interested in the brooch."
      SHOW NOTE TO WIZARD must keep working.
- [x] `yell` (AI, in the pit): "I don't understand that."  SHOUT alone
      fails too.  With nothing to shout, just yell: "You yell.  It
      doesn't help, but you feel a little better."
- [x] `get off spikes` (AI): "You don't see any off spikes here."
      GET OFF X, and GET OUT (OF X), should mean leaving, not taking.
      In the pit, give the "Impaled as you are" line.
- [x] `pull spikes` (AI): "That's not something you can pull."  Same
      line, for PULL, PUSH, REMOVE, BREAK.
- [x] `ask bartender for whisky` (AI): "has nothing to say about that."
      ASK X FOR Y is treated as ASK ABOUT, so even `ask bartender for
      beer` only gets the sales talk.  If X sells Y, make it BUY Y FROM
      X; otherwise fall back to the topic (Ugo's rocks rely on that).
- [x] `ask bartender about drinks` (AI) fails, though "drink" is a
      topic.  Let topics match a plural or singular of themselves.
- [x] `order whisky` (AI): "I don't know the word "order"."  A second
      vote for ORDER, above.
- [x] `follow nilrem`: "I don't know the word "follow"."  He's the way
      to the wizard, so it's worth having: go the way he went, if he
      left this turn or last; otherwise "You've lost sight of him."

From Joe's log (2026-12-23):

- [x] `say can you do it` (Gnome Shaft): comes out as "can you do
      gauntlets".  Don't replace "it" in what follows SAY (or ASK,
      TELL, SHOUT and the like).
- [x] `say "back down"` (Transporter Room): ignored, since Scotty wants
      a verb like "beam".  Said to him there, "down", "back" or "home"
      should be enough.
- [x] `ask bartender about me`: "has nothing to say about that."  Every
      character should have something to say about you, and something
      else once you're alive.  Treat "me", "myself" and "skeleton" as
      one topic, with a general answer as the default.
- [x] `greet ron`: "I don't know the word "greet"."  GREET X should be
      TALK TO X.
- [x] `drop through hole` (In the Tree): "You don't see any through hole
      here."  Ask "Drop what through the hole?"
- [x] `make bridge` (Jungle Path): "I don't know the word "make"."
      BRIDGE is a verb already; have MAKE and BUILD BRIDGE do the same.
- [x] `yes` (Castle Gate): "I don't know the word "yes"."  YES and NO
      deserve a reply: "That was a rhetorical question", perhaps.

All of the above are fixed (`tests/phrases.cmds`, `tests/phrases2.cmds`).

## Missing scenery

Things a room's text mentions, which should be objects (`makeScenery`).

ChatGPT ran into the ones marked (AI).  The rest of the list, for the
rooms it visited, comes from trying EXAMINE on every noun in their text.

All of these are done ("More scenery" in `game.ms`; `tests/scenery.cmds`).
Places you can walk to are extra names for the exit, so ENTER TAVERN
works too.

- [x] The rooms ChatGPT didn't reach (the jungle, the village, the rest of
      the hills, the spaceship, the inner castle) need the same noun-by-noun
      check.  Done (`tests/wilds.cmds`).
- [x] Dungeon: "east grate" (AI), "small grate" and "grates" (only the
      west one exists; the east one is too small, or barred); the water
      or stream; the floor; Hans's hat and beard.
- [x] Guard Room: the stools, coffee tables and weapons rack; the
      steps; "comfort station" for the west door.  (The steel door is
      done: an exit locked with Cliff's steel key.)
- [x] Bathroom: the sink (AI), the stool or toilet (AI, both words), and
      its murky water, which begs to be searched; the wall.  (The mirror
      and the missing window are done.)
- [x] West of Castle: the castle, stream, shack, town and forest.
- [x] Run-Down Shack: the chewed gum (AI) and the walls.  GET GUM needs
      an answer too (it's holding up the north wall).
- [x] Castle Gate: the street or town, fields, shack, mountains and
      foothills; the gatepost, once the flask is on it.
- [x] South End of Town: the tavern, the Ron Company, the shops, the
      street, the gate.
- [x] Tavern: the table, its sticks and weeds, and the flower; the
      smoke, the lights, the music.
- [x] In Town, by the umbrella shop: the palace, the umbrella shop, the
      street.
- [x] Grasslands (three rooms): the palace (AI) and the grass in all of
      them, the town in the first, the breeze or wind in the others.
      Only the room by the palace has any.  The palace is the main lead,
      so EXAMINE PALACE should say more as you get closer.
- [x] Umbrella Shop: "red umbrella", "blue umbrella" and so on; Ian's
      nametag.
- [x] In Town, uptown: McSlop, the -R-Us store under its current name,
      "building", the street; Zeus.
- [x] The -R-Us store: "charms" (AI), and likewise brains, skins and
      flames.  "charm" works; the plural should find the shelves.  Also
      the furs, the ceiling fan and the music.
- [x] North End of Town: "building" and "clerk" ("hotel" is done);
      "talk to clerk" there could repeat the no-vacancy line.
- [x] Edge of Forest, both Forest Paths, Fork in Path: the forest or
      trees, and the path.  (There's nothing to examine in any of them.)
- [x] Happy Hotel: the bed, the mirrored ceiling, the bathroom and the
      shower.
- [x] Cave (54): the paintings, the fireplace, the beer can pyramid.
      Also its text calls the entrance a "door"; make it "entrance".

## Bugs

- [x] `x me`: "You see yourself.  The yourself contains:" and then
      the inventory.  Describe the player instead (bones, flesh, what
      you're wearing), the way the bathroom mirror should.  Done
      (`Player.desc`; tests: castle, gnomes, pit, ember, desire,
      resurrection).
- [x] Cliff kills you while you're wearing the suit, which "covers you
      from head to toe".  He looks only for the robe and gauntlets; the
      suit should do as a disguise too (with a remark from him).  Done
      (`tests/ember.cmds`).
- [x] You can wear the robe and the suit at once.  Make you take off
      the robe (and gauntlets) first; the suit has gloves of its own.
      Done; each refuses to go on over the other.  Gnolan now wants the
      suit off too (`tests/ember.cmds`).
- [x] The `goals` checklist ticks off only what you're carrying.
      Ingredients left in the Wizard's Shack should count too, as they
      do for the wizard (`inShack`).  Done (`tests/resurrection.cmds`).
- [x] After the resurrection you can't get your free beer if you still
      have one from before.  Give a second mug, or have the bartender
      top yours up.  Done: he empties your old mug and refills it.  If
      you've left a beer somewhere, you can also buy another now
      (`tests/resurrection.cmds`).
- [x] The shot glasses stay on your eyes once they're full of saliva.
      Lower them automatically when the serpent has spat.  Done
      (`tests/serpent.cmds`).
- [x] It wasn't clear how to restart Cliff's quiz.  Now anything you say
      to him does it (`guard.wantsQuiz`; `tests/resurrection.cmds`).
- [x] Dungeon (AI, and Joe): the room text never mentions the heavy
      wooden door to the north; you find it only by trying NORTH, or
      EXITS.  Mention it.  Done.
- [x] In the pit, `ask hans for help` (AI) got his startled "Yumpin
      Yehosophat!", the first-meeting reaction, because nobody had
      talked to him yet in that game.  Once he's been freed, skip it.
      Done; his startled line now comes only if you speak to him before
      you free him (`tests/pit.cmds`).
- [x] Castle Gate (AI transcript): "Cliff unhooks a battered tin
      flask...", before you've learned that the guard is Cliff.  Say
      "the guard" until then.  (Hans has the same problem; see Ideas.)
      Done: `guard.named` says "the guard" until he or the bartender
      tells you his name, or you call him Cliff yourself
      (`tests/desire.cmds`).
- [x] Base of a Cliff: the text names the cave (north) and the path
      west, but not the way you came in (southwest, to the fissure).
      Players tried `south` and `southeast`.  Mention it.  Done.
- [x] You can win without a brain.  Neither Gnolan nor the wizard checks
      (`wizard.brainDone`), so you can skip it, save 19 gold, and lose
      only its 12 points.  Perhaps Gnolan should tap your skull, hear the
      echo, and send you back to the wizard first.  Done, and the guards
      let you back in (`tests/gnomes.cmds`).
- [x] The ember could burn the robe and gauntlets, now that you have to
      carry them while you wear the suit.  It never does now
      (`tests/ember.cmds`).

## Clues and dead ends

The run's main lesson.  None of these is broken, but together they kept
a careful player from finding the wizard or any money in 150 turns.

- [ ] **The pit** (AI, its top complaint): it looks unwinnable.  PRAY is
      the way out, but the clues are the evangelist's hint, which costs
      money, and DIAGNOSE, which HELP doesn't list.  ChatGPT fell in
      before meeting him, spent 18 turns there, and restarted.  Clue it
      in the pit itself: say in HELP that DIAGNOSE exists; after a few
      turns there, have Hans fold his hands and mumble something, or
      the narrator remark that there are no atheists in spike pits.
- [ ] In the pit, Hans is right there and no use.  ChatGPT asked him for
      help seven times and got his stock mumbles.  Give him an answer
      there (he tugs, you yelp, he stops), ideally one that points up.
- [ ] **The wizard** (AI): you hear of him by asking the bartender about
      "wizard", "palace" or Nilrem, or by TALK TO NILREM as he walks
      ("Got a wizard to see about a job").  ChatGPT asked the bartender
      only about drinks, and met Nilrem walking but used ASK (`ask
      nilrem about palace`), and he has no topics.  Give him the palace,
      wizard, wind and magic, and let anything else get his TALK line.
      When he leaves the tavern, have someone say he's off to see the
      wizard again.
- [ ] **Money** (AI): it carried the brooch to four shopkeepers and
      never tried to sell it.  Nothing suggests that anyone buys things.
      When you can't afford something, the shopkeeper could eye the
      brooch, if you have it; or give the bartender a "money" topic.
      The player might try `TRADE BROACH FOR WHISKY` (etc.); each 
      shopkeeper should reply (in character) something along thi lines
      that they don't barter, but they'd be happy to buy the brooch if 
      you're selling.
- [ ] When you can't afford something, say what it costs (AI).  Now you
      get only the tree up your nose.
- [ ] **The umbrella** (AI): the free umbrella and the gale invite you
      to open it, and it kills you with no warning.  Ian's "Two out of
      three" is easy to miss.  Let it tug hard at your hand if opened
      in the breezier grasslands, and mention the smoking mountain
      in the east somewhere a player will see it first.
- [ ] **Whisky** (AI): the flask smells of it, so it went to the tavern
      to get a refill for the guard.  A fair guess, and a red herring.
      Give the bartender a "whisky" topic that closes it off.
- [ ] Topics people expected (AI): the evangelist on resurrection, Zeus
      and prayer; Ian on the palace and the wind; Ron and the proprietor
      on their merchandise and prices; the bartender on money.
- [ ] The goal "Find someone who can help you" (AI) gives no direction.
      Perhaps "Find someone who can help you.  Somebody in town must
      know something."

Checked, and not a problem:

- The review says that Edge of Forest's "North is ye olde run-down
  shack" is wrong.  It isn't: north does go to the shack.
- The pit isn't a softlock, as the review half suspected (PRAY).

## Ideas

- [ ] Nilrem's incantation should allow small typos ("footen on the
      waza"): compare with `editDistance` from stringUtil.
- [ ] Reveal Hans's name somehow (he says it when freed, or the guard
      does), and from then on call him Hans in his room line.  (AI:
      TALK TO MAN gives "Hans' head snaps up", with no introduction.)
- [ ] Vary the "You see a key here." lines (Joe, in the shack): give
      more things a `descInRoom` of their own, or let the library take
      turns with a few wordings.
- [ ] Show "(open)" after the communicator in the inventory when it's
      open, as the umbrella does.
- [ ] When the gale blows you back to town, Hans "follows faithfully".
      Better: "Hans tumbles to a stop next to you."
- [ ] Say "Cliff the guard is here" instead of "The guard is here", once
      you've learned his name.
- [ ] Make the false ending falser: suggest typing RESTART to play
      again, or CREDITS to read the credits (and add CREDITS).
- [ ] For the Mini Micro version: list the obvious exits in the status
      bar.
- [ ] The town and grasslands reuse room names ("In Town" twice,
      "Grasslands" and "Forest Path" too), which makes mapping hard once
      descriptions are brief (AI).  Perhaps "Uptown" for the north one.
- [x] Let the player tell Hans to wait, and to follow again.  Done
      (`tests/serpent.cmds`).
- [x] A `goals` command: the big goal (be a living man again), plus
      the next step, from what the player has learned so far (the
      wizard asked for a brain), never from what they haven't found
      yet.  Say what, not how.  During the ingredient hunt, list the
      note's eight items, checked off as you get them.  After the false
      ending, just "You are a living knight again.  What more could you
      want?"  Done (the Goals section of `game.ms`; tests: castle,
      wizard, gnomes, town); it also says when you've missed a chance
      for good (the guards kept the gadget, or you can't afford what
      you still need).
- [ ] Maybe hide the key in the robe's pocket, so you must look in the
      robe to find it.  (Possibly too hard.)

- [x] Hide the brooch until you search for it.  The original hid it
      until you typed LOOK; instead, list a "pile of trash" in the
      dungeon and find the brooch when you search the trash.
- [x] Don't list exits in room descriptions by default (the grate,
      doors): the room text already mentions them.  A game can still
      make a particular exit listed.
- [ ] Selling the brooch barely provides enough money to win the game;
      fix that via the McSlop mini-game.
- [ ] Freeing Hans first says the "key fits the shackles too"; we
      should switch that based on which you do first (unlock door or
      free Hans).  (AI: it freed Hans first in all three attempts.)
