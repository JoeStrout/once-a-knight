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

From ChatGPT's third run (2026-12-23, 10:16, seed 7, brooch worth 60).
All of these still happen; the ones it didn't remark on are marked (*).

- [x] `ask hans about door` (Dungeon) (*): "Vat door?" says Hans, beside a
      big wooden door.  `hans, open door` does the same.  It's the vault
      topic, which applies in every room.  Outside the Mechanical Room,
      let him answer according to whether there's a door here ("Is locked.
      You sink I am here for ze rat?").
- [x] `take umbrella` (Umbrella Shop): "You'll have to buy that," though
      Ian has just said they're free.  Taking a thing whose price is 0
      should do what BUY does; so should `get red umbrella`, which gets
      "If you'd like an umbrella, just ask!"
- [x] `ask proprietor about brains` (Brainz-R-Us) (*): "We are whatever you
      need us to be", with the brains on the shelf.  If he has that thing
      in stock, give its price and patter; keep the "step outside and come
      back in" line for things he hasn't got.
- [x] `ask bartender about brooch` (*): "Brooch?  What brooch?", even when
      you're carrying it and he's just offered to buy it.  If you have it,
      answer as SHOW does.  (Ian and the proprietor too.)
- [x] `yell for help` (In the Pit) (*): You yell, "for help".  Print "You
      yell for help." instead (CALL and SHOUT too).
- [x] `hans, climb wall` (In the Pit): he answers as if asked to pull you
      again.  Give him a line of his own about climbing out or going for
      help (`hans, get help` too), still with no hint: the walls are slick,
      say, or he won't leave you.
- [x] `flush toilet` (Bathroom): "I don't know the word "flush"."  It needs
      a joke; whatever is in there could have an opinion.
- [x] `ask buff about food`, `ask buff about menu` (McSlop): "has nothing to
      say about that."  Buff has no topics at all.  Give her the food, the
      menu, the prices under the tape, and a job (for the mini-game).
- [x] `ask bartender about constance` (Tavern) (*): "has nothing to say",
      right after he's told you about the young Baroness.  It's the
      natural question for anyone who has read the brooch.  Decided
      (Joe): he doesn't know the Baroness's first name, so give him a line
      that says so, and doesn't connect the two.
- [x] `ask proprietor about wind`, `ask bartender about ron` or `town` or
      `hotel`, `ask evangelist about mercury` (*, partly from trying things
      nearby): "has nothing to say about that."  Low priority; a better
      general reply for each person would cover most of these.

From the same run, resumed for turns 151-450 (it got its brain, flesh and
skin, the bed rock and the Desire, 99 points).  (*) as above; all of these
still happen.

- [x] `x bed rock` (Cave), before you've seen the note: "...but the note
      didn't say you couldn't bring extra."  Leave that part out until the
      note has been read.
- [x] `put wind in shot glass` (Grasslands Near Palace) (*): "You'd need a
      very large jar, and a lid with a very good seal."  It then spent its
      last 25 turns asking shopkeepers for a jar, but the answer is a corked
      bottle, and not in town.  Say "a good big bottle, and a cork that
      fits" instead.
- [x] `ask wizard about ingredients` (*), before there is a note: "Did I
      leave a note?"  It searched the bookcase for one.  Until he's written
      it, "ingredients" could get "One thing at a time.  Brain first."
- [x] `take both shot glasses`: "You don't see any both shot glasses here."
      `take two glasses` and `take both` fail too.  Let BOTH, or the right
      number, go with a thing that is a pair (the gauntlets too).
- [x] `x bottle` (Wizard's Shack), with the note there: describes the shelves
      of bottles, not the one on the note.  Give that one its own line,
      which should make clear it's not worth having.
- [x] `look behind bookcase`: "I don't understand that."  Make LOOK BEHIND X
      work everywhere (as LOOK UNDER does for some things), with a glimpse
      of Fred here.  `move bookcase` and `talk to ball` want replies of their
      own: Fred is shy.
- [x] `climb fire escape` (Happy Hotel, from inside): "That's not something
      you can climb."  It should take you down, as EAST does.
- [x] `ask captain about machinery` (also cave, permission) (Cave
      Entrance): "has nothing to say", though his head has just turned
      "longingly" toward the machinery.  It should get the gadget answer.
- [x] `ask proprietor for jar` (Brainz-R-Us, sold out) (*): "has nothing to
      say about that."  With his one item sold he no longer counts as a
      shopkeeper.  It should be "doesn't seem to have any", or better, his
      "step outside" line.
- [x] `buy 560 degree flame` (Flamze-R-Us) (*): "doesn't seem to have any."
      Let him say how hot his flames are, which would also warn you off
      wasting 7 gold on one.
      He now has patter for each of his wares while it's in stock (ASK
      PROPRIETOR ABOUT FLAME), and says it's not much over 200.
- [x] Gnolan's examination: "continues to make notes and poke at your bones"
      comes six turns running, and it wondered if it had missed a step.
      Vary the lines so that something is seen to progress.
- [x] An open umbrella does nothing against the serpent, but it's a sensible
      idea (it carried one for that) and gets no reaction (*).  One line as
      it fails would do: the spit comes in under it, say.
- [x] `save a` saves as "game" (*): the parser drops the "a" as an article.

All of the above are fixed (`tests/clues3.cmds`, `tests/clues4.cmds`,
`tests/gnomes.cmds`, `tests/clues2.cmds`).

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

- [x] **You can run out of money for the charm, and GOALS doesn't say so.**
      The run ended in this state: it bought the store flame (7) and then a
      beer (1), leaving 9 gold, and the charm (for the Heart of Ice) costs 10.
      `goals.stuck` stops counting money once Gnolan is done
      (`if gnolan.doneWorking then return false`), and never counts the charm.
      It should count the skin and the charm until you've bought them.
      Mind that at the normal 45 the essentials plus the charm (53) can't
      be paid for at all until the mini-game exists, so the warning must
      allow for what you can still earn.

## Clues and dead ends
- [x] **A refund for the store flame** (Joe): buying it used to be a hard
      block, noticed only much later.  SELL, GIVE, RETURN or TRADE it to the
      proprietor, or ask him for a refund, and he grudgingly gives your 7
      gold back (`proprietor.refund`).  Ron never sold it, so he only sends
      you to "the fellow up the street" with the guarantee.

The run's main lesson.  None of these is broken, but together they kept
a careful player from finding the wizard or any money in 150 turns.

- [x] **The pit** (AI, its top complaint): it looks unwinnable.  PRAY is
      the way out, but the clues are the evangelist's hint, which costs
      money, and DIAGNOSE, which HELP doesn't list.  ChatGPT fell in
      before meeting him, spent 18 turns there, and restarted.  Clue it
      in the pit itself: say in HELP that DIAGNOSE exists; after a few
      turns there, have Hans fold his hands and mumble something, or
      the narrator remark that there are no atheists in spike pits.
- [x] In the pit, Hans is right there and no use.  ChatGPT asked him for
      help seven times and got his stock mumbles.  Give him an answer
      there (he tugs, you yelp, he stops), ideally one that points up.
- [x] **The wizard** (AI): you hear of him by asking the bartender about
      "wizard", "palace" or Nilrem, or by TALK TO NILREM as he walks
      ("Got a wizard to see about a job").  ChatGPT asked the bartender
      only about drinks, and met Nilrem walking but used ASK (`ask
      nilrem about palace`), and he has no topics.  Give him the palace,
      wizard, wind and magic, and let anything else get his TALK line.
      When he leaves the tavern, have someone say he's off to see the
      wizard again.
- [x] **Money** (AI): it carried the brooch to four shopkeepers and
      never tried to sell it.  Nothing suggests that anyone buys things.
      When you can't afford something, the shopkeeper could eye the
      brooch, if you have it; or give the bartender a "money" topic.
      The player might try `TRADE BROACH FOR WHISKY` (etc.); each 
      shopkeeper should reply (in character) something along thi lines
      that they don't barter, but they'd be happy to buy the brooch if 
      you're selling.
- [x] When you can't afford something, say what it costs (AI).  Now you
      get only the tree up your nose.
- [x] **The umbrella** (AI): the free umbrella and the gale invite you
      to open it, and it kills you with no warning.  Ian's "Two out of
      three" is easy to miss.  Let it tug hard at your hand if opened
      in the breezier grasslands, and mention the smoking mountain
      in the east somewhere a player will see it first.
- [x] **Whisky** (AI): the flask smells of it, so it went to the tavern
      to get a refill for the guard.  A fair guess, and a red herring.
      Give the bartender a "whisky" topic that closes it off.
- [x] Topics people expected (AI): the evangelist on resurrection, Zeus
      and prayer; Ian on the palace and the wind; Ron and the proprietor
      on their merchandise and prices; the bartender on money.
- [x] The goal "Find someone who can help you" (AI) gives no direction.
      Perhaps "Find someone who can help you.  Somebody in town must
      know something."

Done (`tests/clues.cmds`, `tests/clues2.cmds`), with two decided by Joe to
be lighter than suggested above:

- The pit: no change to HELP, and nothing from Hans that points to prayer.
  If you've met the evangelist and thrash about (six futile commands), the
  narrator says once, "You wonder what the evangelist would have to say
  about this."  If you haven't met him, you're probably stuck, and that's OK.
- The umbrella: only a small tug when you open it in the windy grassland (20).
  A few sudden deaths are fine; that's what SAVE is for.

Checked, and not a problem:

- The review says that Edge of Forest's "North is ye olde run-down
  shack" is wrong.  It isn't: north does go to the shack.
- The pit isn't a softlock, as the review half suspected (PRAY).
- The third run's review asks for a warning before the pit, and a way to
  survive the serpent once blinded.  The pit is meant to be hard (see above),
  and FLEE does save you from the serpent.  The run never saw the evangelist
  remark in the pit, rightly: it had restarted, and hadn't met him that time.
- It also asks why south from West of Castle doesn't match north from Edge of
  Forest.  That's the original's map, and both rooms' descriptions say so.

- [x] **Bottles in the wizard's shack** (Joe): the scenery there includes
      bottles, a confusing red herring now that the wind hint sends you
      looking for "some sort of bottle you can close".  Tweak the wording
      so there are none: the "rows of bottles" in the room description,
      `wizardBottles` and its `bottles` object, and the small bottle
      holding down the note (`noteBottle`).  Done: heaps of ingredients on
      show, and a petrified toad on the note (`tests/gnomes.cmds`).

## Fourth run (AI, brooch 75, 450 turns, 99 points)

A fresh game (`playtests/20261223-115911-seed7`): brain, flesh, skin, the bed
rock and the Poison Saliva.  It stopped at the turn limit with 7 gold left.
It was played before the shack's bottles were removed.
All fixed; see `tests/gnomes2.cmds` and `tests/phrases3.cmds`.

Bugs:

- [x] **The gnome captain sells the Veg-O-Matic back** for 15 gold (`ask
      captain for veg-o-matic`), even while he's playing with it.  The bribe
      keeps its price when he takes it (`guardsContain`), so it counts as his
      stock.  Set its price to null there.  But fix the next item too: this
      bug is all that saved the run.
- [x] **Visiting Gnolan too early is a hard block.**  It hadn't been told
      about him, bribed its way in out of curiosity, was told "come back
      tomorrow", and left.  The guards won't let you in again, Ron has no
      more, and GOALS (rightly) says you've missed your chance.  You're
      warned once at the exit, but only after the gadget is gone.  Suggest:
      once the wizard has sent you to Gnolan, saying so to the captain gets
      you in, as you've already paid (`gnolan.expecting` does most of this).
      Done that way (`captain.vouched`), whether or not you got in the first
      time.  The captain now hints that somebody important has to send you,
      and GOALS no longer says you've missed your chance.
- [x] The guard "gasps in horror when he sees your zombielike flesh" even
      when you're wearing the tan skin (`guardSeesFlesh` checks only
      `gnolan.doneWorking`).  You do still need the disguise, so say what
      gives you away: no pulse, no breath, or the smell.
- [x] `give sandwich to rat`, `give sandwich to demon`: "The rat can't
      contain things."  Creatures that are scenery need a refusal of their
      own.
- [x] `use umbrella on pit`: "on a spikes".  Plural names need no article.
- [x] `ask gnome about brain` (Gnome Shaft): "Gnomes has nothing to say".
      It should be "The gnomes have", or better, reach Gnolan.

Unhelpful replies:

- [x] `ask gnolan about wires`: "has nothing to say", just after he says
      that people usually ask what the wires are for.  He needs topics:
      wires, bucket, staff, work, tomorrow, brain, the contraptions.  Gnolan,
      the captain and Cliff need general "don't know" lines too.
- [x] `ask ron about merchandise`: still sells you the Veg-O-Matic after
      you've bought the only one.
- [x] `ask proprietor about merchandise` should get the pitch for whatever
      is in stock, as asking for it by name does.
- [x] `ask bartender about desire`, `flame`, `pit`, `vine`: general replies.
      He's where it goes for clues, so Desire at least could have a rumor
      (the hotel is always full, say).  Nothing on the pit.
      Done for Desire; flame, pit and vine still get general replies.
- [x] `climb cliff`, `climb mountain`, `pull vines`, `search ground`: "not
      something you can climb", and so on.  Say why: too sheer, too firmly
      rooted, nothing there.
- [x] `remove finger`: "You're not wearing that."  `detach hand`, `take rib`:
      not understood.  A skeleton will try this; it deserves a joke.
- [x] `restore NAME then ...` drops the rest of the line without saying so.
- [x] `wait until tomorrow`: "You don't see any until tomorrow here."  It's
      Gnolan's own suggestion.
- [x] `tell hans to go southeast`, `tell hans to take flask`: "I am not your
      butler."  Fine, but scouting ahead might get a line of its own.

Verbs and phrasings:

- [x] `knock on door`, `lift hat`, `scare hans`, `read sign`, `read books`,
      `jump southeast`, `put hands in pockets`.
- [x] `hold umbrella in front of face`, `point umbrella northwest`, `tilt
      umbrella`, `use umbrella as shield`: it spent about ten turns on this,
      after "The sserpent sspat under it" suggested that the angle was the
      trouble.  Reword that line so it rules the umbrella out, and give
      these one shared reply.

Nouns:

- [x] Hood and pockets (robe), gnawed bones (trash; `take bone from trash`),
      `look in hat`, the spider in the sink, the gauges (Gnome Shaft), the
      twigs (Cave), the ground, the vines at the second Jungle Path (27),
      `search shack`.

Worked well: the serpent and the shot glasses (its favorite), the rock
exchange, Hans in the pit, the proprietor's pitch for the brain, and the
bartender's rumors about ice, dragon and serpent.  It sold the brooch at once.

Checked, and not a problem:

- The evangelist's remark never came in the pit because it made only three
  futile attempts there, and it takes six.
- It asks for a warning before the pit, before the hotel couple, and to leave
  the serpent at once.  Decided already: sudden deaths are what SAVE is for.
- It thought the stubby bottle on the note was a clue, and tried to open it.
  That's the red herring Joe noticed; it's a toad now.

## Fifth run (AI, brooch 75, 1058 turns, 207 points)

A fresh game (`playtests/20261223-150459-seed7`), with the fourth run's fixes
in: brain, flesh, skin, and the bed rock (one ingredient of eight).  It
stopped at the turn limit with 15 gold left.  It died twice (the hotel couple;
Cliff, seeing it undisguised) and restored out of the pit twice and the
serpent twice.

Resumed for turns 451-758 (it hit the token limit), it did far better: Desire,
the West Wind, the Poison Saliva and the elixir, so five ingredients of eight,
then the tribe, the communicator and the spaceship.  It stopped at Another
Fork, just back from the ship with the suit and the box, needing the Heart of
Ice, the ember and the lint.  One more death (it stopped to examine the
serpent).  Items from this part are marked (2).

Resumed again for turns 759-1058, marked (3): out of the persontrap and over
the slowsand at once, then the Heart of Ice and the ember, so seven of eight.
The dragon ate it twice.  It has the sandwich, but hasn't climbed the tree.
It stopped at the Castle Gate, **unable to get back to the wizard** (see the
first item below), except by restoring a save.  Replayed from there by script,
the game can still be won, but only by someone who knows the chant: lint,
chant, resurrection, 262 points.

Unless noted, each item from the first two parts was tried again on the
current game, and still happened.  Those marked (3) come from the transcript.

What's done is tried in `tests/nilrem.cmds`, `phrases4.cmds`,
`phrases5.cmds`, `gnomes2.cmds` and `lint.cmds`.

Hard block:

- [x] (3) **Leave the bed rock in the wizard's shack, without having heard the
      chant, and you can never get back in.**  It crossed the gale by weight
      alone, so it never learned the chant.  It sensibly left the rock with the
      other ingredients, and was blown back the next time.  Nilrem has left with
      the wizard by then, so nobody can teach the words; Ugo gives only one
      rock; and GOALS still ticks everything in the shack and says nothing.
      Checked by replaying the run: with all eight ticked, WEST still blows you
      back.
      Done (Joe's way): Nilrem goes fission with the wizard only once you've
      heard the whole chant; until then he keeps making his trips.
      `tests/nilrem.cmds`.

Clues that led nowhere, or astray:

- [x] **The exit warning in the Gnome Shaft keeps you there.**  Having gone in
      before the wizard sent it, it tried to leave, read "you doubt they'll
      let you in a second time without a very good reason", took that to mean
      there was something to do now, and spent 25 more turns on Gnolan (45 in
      all).  Leaving is harmless since `captain.vouched`.  Suggest: drop
      `shaftWarning`, or turn it round: he really won't help until somebody
      he knows has sent you.
      Done: dropped `shaftWarning`.
- [x] Gnolan could give the same nudge himself.  `show brain to gnolan` (and
      `ask gnolan to install brain`) gets "Everybody ought to have one", and
      `give brain to gnolan` a polite refusal.  He could say that brains
      aren't his line, but he knows an old man who does them.  `ask gnolan
      about palace`, `nilrem` and `wind` get only his general lines; he and the
      wizard are old friends, so "palace" at least should get something.
      Done.
- [x] **`ask bartender about end of the earth`**: "That's a new one on me",
      one turn after he said his brother-in-law went there for a bottle.
      `brother-in-law` fails too.  It took the phrase for a place, rightly,
      and then dropped it.  Give him a topic for both (also "end of the
      world", "edge of the world"), still vague.
      Done.
- [x] Cliff's flask was its largest time sink at first: four visits, the last
      with `tell hans to take flask` ("I haff only two hands").  Resumed, it
      learned in the hotel what the flask was for ("The note did say a flask"),
      and solved it on the next visit with `tell hans to distract cliff`.  So
      the puzzle works.  Optional: let that refusal hint that he'd rather talk.
      Done after the sixth run asked him the same thing.
- [x] `x shot glasses`: "like the kind often found lying around taverns", and
      `look through glasses`: "You find nothing of interest."  It did get the
      goggles idea in the end, by way of `cover eyes with robe`.  LOOK THROUGH
      should say what you see: everything, but rounder.
      Done.
- [x] (2) **The gum in the shack** is a red herring that it can't let go of:
      about a dozen more turns on it, and the review lists it as an unsolved
      puzzle.  `take piece of gum`, `get gum with umbrella` and `hans, take
      gum` or `hold up wall` fail without saying why.  Say once, plainly and
      jokily, that nobody could want it: "It's been chewed.  By many people."
      Done.
- [x] (2) **Heating the store flame** took about 25 turns: the fissure and Ugo's
      fire, in ten or so wordings.  The fireproof suit now has it thinking of
      somewhere hotter, which is right.  No hint needed (see below), but HEAT
      and WARM are unknown words, and `put flame in fissure` (or fireplace) says
      it "can't contain things".  One reply for all: a flame is as hot as it
      is, and you can't talk it up.
      Done.

- [x] (3) **The dragon.**  It stood under the tree, read "(Hint, hint.)" about the
      claw marks, and never typed CLIMB or EXITS (which lists "up").  It had
      the right bait: it dropped the sandwich at the cave mouth, waited, got no
      reaction, and gave up on food.  Fair enough to leave hard, but LISTEN is
      an unknown word there, and should say what `x noises` does ("between a
      snore and a growl").  Optional: when the sandwich is dropped outside, the
      snoring could pause for a sniff.
      Done: LISTEN.  (The sniff is not done.)
- [x] (3) The bartender's Connie, who "does the laundry", became a lead for the
      lint: laundry has lint.  It asked him about her, laundry, lint and wives.
      Either give "laundry" a line that closes it off, or change her job.
      Done.
- [ ] (3) The castle took about 60 turns (the steel door, the brooch, "I am a
      knight", `ever yours constance`), as Cliff will talk of the knight he's
      waiting for at any time, but nothing works until you're alive.  Optional:
      have him add that the knight was a healthy-looking fellow, by her account,
      with a good color.
      Left as it is (optional).

Wrong or misleading responses:

- [x] (3) `put ember in box` (Volcano) only picks it up; you have to say it again,
      while the ember could be burning what you carry.  Do both at once.
      `take ember with box` ("not something you can take") should do the same.
      Done.
- [x] (3) Scotty gives the same "Back down, or somewhere else?" to every place it
      guessed: volcano, sun, fissure, dragon, engine room, castle, space,
      fission, palace, reactor, and `where can i go`.  One line for a place he
      can't reach would stop the guessing: he can only put you down where he can
      see you'd fit, say.
      Done.
- [x] (2) **Asking for the mountain from the ground gets no answer.**  `say beam
      me to the mountain`, with the communicator open and Hans there, gets only
      one of Hans's mumbles, so the right idea looks wrong.  (`communicator.hear`
      acts only on "up", and otherwise speaks only if you name Scotty or are
      alone; even then it's just "Aye, sir?")  Have Scotty answer whenever
      the request is for the mountain: "I cannae do it from down there, sir.
      Ye'll have to come up first."  Found by trying what
      the AI might do next.  (3) It did meet the same silence aboard, in the
      Corridor: `say beam me down to the mountain`, communicator open, gets
      nothing at all.  It then tried SAY MOUNTAIN in the Transporter Room, which
      worked.  Have him answer in the Corridor and Locker too.
      Done.
- [ ] (2) Optional: `x platform` (Transporter Room) says only "A round metal
      platform, quietly humming."  It could add that there are no controls, so
      whoever works it must be listening.  Skip it if that's too much help:
      TALK TO SCOTTY already gets "Where to?"
      Left as it is (optional).
- [x] `x lock` and `pick lock with brooch` (Dungeon): "You don't see any lock
      here", though the door has "a stout lock".  Make "lock" and "keyhole"
      names for the door, and give PICK LOCK a refusal of its own.
      Done.
- [x] `x west grate` doesn't say that it's open, or that you might fit.  The
      east one says it's rusted solid, so this one should differ.
      Done.
- [x] `take staff`, `get gizmo` (Gnome Shaft): "Get Gnolan???", since they are
      names for Gnolan himself.  `get polearm` does the same with the guard.
      Make them scenery, with a refusal from the owner.
      Done.
- [x] `ask gnolan for staff`, `ask cliff for flask` (or whisky): answered as if
      you'd asked *about* it.  ASK X FOR Y could try a refusal first when Y is
      something X has with him, and fall back to the topic otherwise.
      Done.
- [x] `ask gnolan about veg-o-matic`: "That one runs that one."  It's a gadget
      his own guards are playing with; it deserves its own line.
      Done.
- [x] `put bed rock on spikes` (and on the fireplace): "That's not something
      you can put."  Clearly you can.  When the first object is there, blame
      the second: "You can't put anything on the spikes."
      Done.
- [x] `put bed rock against wall`, `put bed rock across pit`: "You don't see any
      bed rock against wall here."  Teach the parser AGAINST, ACROSS and OVER
      as prepositions for PUT.
      Done.
- [x] "You drop a bed rock", "You see a bed rock here": there's only one, and
      it's a chunk of Ugo's furniture.  Use "the bed rock".
      Done.

- [x] (2) **Buff sees a skeleton after you have flesh and skin**: `buy food`
      still mentions "your hollow eye sockets" and "your bony feet".
      `buff.noStock` always prints `buffNoFood`; vary it by stage (bones,
      flesh, skin, alive).
      Done.
- [x] (2) `take fire from fireplace` (Cave): "doesn't seem to contain any fire",
      with a small fire burning in it.  `take fire` gets the reply about rocks,
      and `put flame in fire` takes the fire for the flame you're carrying.
      Make the fire a thing of its own.
      Done.
- [x] (2) `close door` (Locker): "nothing there to close", though the text says
      there's room to "allow the door to close", with footsteps outside.  Let
      it close: the footsteps go by, and you open it again.  (3) It tried again,
      and `close locker door`.
      Done.
- [x] (2) `open box`, `close box` (Locker): "not something you can open."  It
      holds things, and looks like a lunch box, so say it has no lid, or that
      it's open already.
      Done.
- [x] (2) `jump southeast` at the pit walks you in without a word.  Since JUMP
      now means going that way, say here that you jumped, and it wasn't far
      enough.
      Done.
- [x] (2) `buy drink` (Tavern): "doesn't seem to have any."  "Drink" should
      mean the beer.
      Done.
- [x] (2) `buy brooch` from the bartender who bought it: "won't part with a
      brooch."  Say "the brooch".
      Done.
- [x] (2) `remove skin` (not retried): "You're not wearing that."  It closed
      "permanently without a seam"; say so.
      Done.

Verbs and phrasings:

- [x] (2) `close eyes` (Jungle Path): "You don't see any eyes here."  Just where
      it matters!  Shutting them could work as covering them does, or be
      refused: you'd have to open them to see where you're going.
      Done.
- [x] (3) `throw umbrella to hans`, `throw robe to hans` (Persontrap): "not
      something you can throw", right after he shouts "Trow me ze end of
      somesing".  He should miss, or say it's too short.
      Done.
- [x] (3) `enter flower` (Jungle Path): the text says you could take a bath in it.
      Done.
- [x] (3) `x armor` (Castle Gate), `x rusted grate` (Dungeon): not known.
      Done.
- [x] (3) `give flame to ball` (Wizard's Shack): "The ball of light can't contain
      things."  Fred needs the refusal the rat and demon got.
      Done.
- [x] (2) `cut vine with key`: CUT is unknown.  Answer as PULL VINES does.
      Done.
- [x] (2) `back northwest`, `touch flame to fissure`, `turn up flame`: low
      priority.
      Done: TOUCH FLAME TO and TURN UP FLAME.  BACK NORTHWEST is not done.
- [x] The bed rock as a tool.  It spent about 25 turns carrying it to the pit
      and then the shack, as a bridge, a step and a prop: `stand on bed rock`
      ("I don't understand that"), `lean bed rock against wall`, `support wall
      with bed rock` (unknown verbs).  All sensible, and all should fail for a
      stated reason: too short for the pit; the gum has seniority.  It
      stopped only because the parser gave out.
      Done.
- [x] `pour whisky into shot glass`: "I don't know the word "pour"" (though the
      Desire code uses it).  `fill shot glass with whisky`: "not something you
      can fill."  Give Cliff's whisky a refusal, and POUR a general one.
      Done.
- [x] `catch wind with umbrella` (by the palace): CATCH is unknown.  Treat it
      as TAKE WIND, which gives the bottle hint.
      Done.
- [x] `pull hood up`, `put up hood`, `raise hood`: only `wear hood` works.
      Done.
- [x] `hook umbrella on edge of pit`, `hook spikes with umbrella`: "not
      something you can hook."  One reply for the pit: nothing up there to
      catch on.
      Done.
- [x] `turn off machinery` (Gnome Shaft): "not something you can turn off."
      Gnolan has just said nobody dares; let a gnome slap your hand.
      Done.
- [x] `ask hans about hat`: one of his stock mumbles, though something in it
      moves, and it had tried to look inside three ways.  He should have a word
      about his lodger.
      Done.

Pacing:

- [x] "Hans follows faithfully" was printed 260 times in 758 turns.  Vary it,
      or after the first dozen say it only now and then.
      Done.
- [ ] Getting back to one particular -R-Us shop took six moves of EAST, WEST
      (it wanted the flame, having just passed it).  Perhaps asking the
      proprietor for what he hasn't got could decide what's next.

Worked well: Ugo and the toothbrush (solved at once), the bed rock as ballast
in the gale (it never needed Nilrem's chant), the bartender's rumors, telling
the captain that the wizard sent you, and the wires.  The new line about the
umbrella and the serpent did its job: it gave up on the idea after one try.
In the second half: the flask, the hotel, the bottle, the evangelist's hint
(one gold piece, and it went straight to the pit to pray), and above all the
tribe and the communicator, solved with no wrong guesses and its favorite.
It found the Edge of World by way of EXITS, not the bartender.
In the third part: Hans and the vine, the bridge, the charm for the snowman
(at once), and the umbrella flight, which it called its favorite late discovery.
It opened the umbrella in the gale on a hunch, luckily wearing the suit.
      Left as it is (optional).

Checked, and not a problem:

- It asks for more warning at the pit, the serpent and the hotel.  Decided
  already, and it later solved all three.
- The bartender has no rumor about the flame (or the volcano).  Decided (Joe):
  leave it; the game is meant to be difficult.
- The review says the bathroom mirror still showed a skull once it had skin.
  It never looked again: it used the mirror once, as a skeleton.  The mirror
  does change.
- Security never comes on the spaceship.  It's only atmosphere.
- It says bedrock shouldn't weigh a pound.  It's a joke; it guessed as much.
- It thinks the elixir may be whisky.  The bartender's answer about the doctor
  is meant to be no help, as the pit is meant to be hard.
- The store flame's refund worked: it gave the flame back under the guarantee,
  then bought another, hoping it would be hotter.
- The volcano isn't clued to its satisfaction.  Decided already (no rumor).
- Fred the ball of light, Hans's hat and the thing in the toilet took some turns.
  They're only jokes.

## Sixth run (AI, brooch 75, 829 turns, 122 points)

A fresh game (`playtests/20261223-211014-seed7`), with the fifth run's fixes
in: brain, flesh, skin, the bed rock and the elixir (two ingredients of
eight), the ship, and nothing at all in the last 167 turns.  It stopped at the
API key's spend limit, so there's no review.  The fifth run, with the same
model and seed, had 197 points and six ingredients by then.

Mostly not the game's fault.  It never typed HELP, GOALS or EXITS, never asked
the bartender about an ingredient, and never went north from the North End of
Town.  It also forgot things: it died in the volcano on turn 89, but its notes
no longer said so by the time it had the fireproof suit, nor that it had
guessed the snowy peak was the place for the Heart of Ice.

What's done is tried in `tests/phrases6.cmds`.

- [x] **The serpent blinds you straight through the suit's visor**, without a
      word about it.  Done (Joe's way): the visor saves your eyes, but the
      saliva splashes off it and is wasted, which should turn anybody who is
      only thinking of blocking it toward catching it.  Stay, and it bites.
- [x] "The note did say a flask" (Desire in the wrong vessel) before you've ever
      seen the note.  The same for the elixir's flask.  Done.
- [x] The chief's shades look like the answer to the serpent, and took about 15
      turns; `x shades` only described the chief.  Done: they're painted on.
- [x] The chief's opening sum does come to 0, and saying so got nothing, three
      times.  Done: "Q.E.D."
- [x] `hans, take tin flask`: the second run in a row to try it.  Done: he's no
      thief, he's a talker.
- [x] `take flask from gatepost`, `steal flask`.  Done.
- [x] `take north wall` was the gum.  Done: the wall is its own thing.
- [x] `examine sticks and weeds` described them twice.  Done (`phraseNames` in
      the library).
- [x] `out`, `exit from under bed`, `open door` (Happy Hotel), `crawl west`.
      Done.
- [x] `close visor`, `lower visor`, `break mirror`, `throw shot glass at
      ornament`, `raise flame`, `light path with flame`, `put box in slowsand`.
      Done.
- [x] Otto, the paper cups, the tavern's coaster, and the pit once Mercury has
      filled it in.  Done.
- [x] `ai_play.py`: it shows the model twice as many recent turns, and keeps a
      numbered list of leads for it, which can't get lost when it rewrites its
      notes.
- [ ] Not done: `touch palace`, `put box under tap`, `give sandwich to creature`
      (the one in the toilet).

Worked well: Nilrem's cycling.  It crossed the gale with a rock at first, then
followed him, long after the wizard had gone, and learned the chant.  Also the
pit, the tribe, and swapping one of Ugo's rocks for another.

## Ideas

- [x] ChatGPT wouldn't sell the brooch at first, in case it mattered later
      (third run).  Resumed, it did sell, at turn 224, after three buyers had
      offered the same price.  Decided (Joe): leave it.  Don't have buyers
      say that you can see it again: that's an odd thing to say, and gives
      away part of Cliff's quiz.
- [ ] Money for AI runs: at 60, the brain, Veg-O-Matic, skin and charm leave
      7, so the store flame takes the lot, with nothing for the evangelist.
      (Less pressing now that the flame can be returned.)
      Use `--brooch-value 75` or so until the mini-game exists.
- [x] Leads for the resurrection stage (AI, its first request).  It went round
      town asking about jars, elixir and flames, and nobody knew a thing.
      A few topics that point the way, not to the answer, might do: the
      bartender on dragons, serpents and ice, say.  Done, with bottles
      too; vague ones, as Joe asked.  His word on the elixir is no help, as
      the pit is meant to be hard.
- [ ] You must chant at the gale on every visit to the wizard (AI), five or
      six times in a game.  Perhaps CHANT could say both lines, once you've
      done it yourself.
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
- [x] For the Mini Micro version: list the obvious exits in the status
      bar.  Done (`ui.ms`, `tests/statusbar.cmds`).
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
