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

## Bugs

## Ideas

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
      