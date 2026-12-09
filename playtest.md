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

- [ ] `exit`, `leave` with no direction (Ron Company, Umbrella Shop,
      Happy Hotel): "I don't understand that."  In a room with only
      one obvious exit, take it; otherwise ask "Which way?"
- [ ] `shout look, a skeleton over there!` (Castle Gate): the parser
      splits at the comma, so the shout is "look" and the alarm never
      happens ("You don't see any look here.").  Perhaps don't split
      after SHOUT/YELL/SAY, as with quoted text.
- [ ] `order fries` (McSlop): "I don't know the word "order"."  Make
      ORDER a synonym for BUY.
- [x] `speak to gnomes`: SPEAK TO already worked; the gnomes were
      missing.  Now they're there (`tests/gnomes.cmds`).
- [x] `hide under bed` (Happy Hotel): HIDE, GO/GET/LIE UNDER (or
      BENEATH) BED and the like now hide you (`tests/desire.cmds`).
- [ ] `give coin to evangelist`: "I don't know what coin you mean."
      A singular "coin" or "gold piece" should mean 1 gold piece.
      `give 2 coins to X` fails the same way.
- [ ] `pay 1 gold to evangelist`, `donate 2 gold to evangelist`: "You
      don't see any 1 gold here."  PAY and DONATE should take an amount
      the way GIVE does.

## Missing scenery

Things a room's text mentions, which should be objects (`makeScenery`).

- [ ] Guard Room: the locked steel door to the north (the Baroness is
      behind it; the skeleton key doesn't fit), and the stools, coffee
      tables and weapons rack.
- [ ] Bathroom: the mirror, which should show your current state (bare
      bones, skin and bones, and so on); also the sink, the missing
      window and the stool.
- [ ] North End of Town: "building" and "hotel" should find the hotel's
      front door; "talk to clerk" there could repeat the no-vacancy line.
- [x] Happy Hotel: the bed, the mirrored ceiling, the bathroom and the
      shower.
- [ ] Cave (54): the paintings, the fireplace, the beer can pyramid.
      Also its text calls the entrance a "door"; make it "entrance".

## Bugs

- [ ] `x me`: "You see yourself.  The yourself contains:" and then
      the inventory.  Describe the player instead (bones, flesh, what
      you're wearing), the way the bathroom mirror should.
- [ ] Base of a Cliff: the text names the cave (north) and the path
      west, but not the way you came in (southwest, to the fissure).
      Players tried `south` and `southeast`.  Mention it.

## Ideas

- [ ] Nilrem's incantation should allow small typos ("footen on the
      waza"): compare with `editDistance` from stringUtil.
- [ ] Reveal Hans's name somehow (he says it when freed, or the guard
      does), and from then on call him Hans in his room line.
- [ ] Let the player tell Hans to wait, and to follow again.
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

- [x] Hide the broach until you search for it.  The original hid it
      until you typed LOOK; instead, list a "pile of trash" in the
      dungeon and find the broach when you search the trash.
- [x] Don't list exits in room descriptions by default (the grate,
      doors): the room text already mentions them.  A game can still
      make a particular exit listed.
- [ ] Selling the broach barely provides enough money to win the game;
      there should be a second (probably smaller) source of coins.
- [ ] Freeing Hans first says the "key fits the shackles too"; we
      should switch that based on which you do first (unlock door or
      free Hans).
      