// Once a Knight
//
// An interactive fiction by Joe Strout, originally in Applesoft BASIC
// (mid-1980s), now being finished in MiniScript.
//
// This first pass covers only the castle: the dungeon where you wake,
// the guard room and bathroom above it, the yard west of the castle,
// and the run-down shack.  It is mainly a test bed for the library.

import "textAdventure"
textAdventure.useGlobals

//----------------------------------------------------------------------
// Helpers
//----------------------------------------------------------------------

// Make a room with the given name and description.
makeRoom = function(name, desc)
	room = new Room
	room.name = name
	room.desc = desc
	return room
end function

// Make a thing with the given name, alternate names and description,
// and put it in the given place.
makeThing = function(name, altNames, desc, location, proto=null)
	if proto == null then proto = Thing
	thing = new proto
	thing.name = name
	thing.altNames = altNames
	thing.desc = desc
	thing.moveTo location
	return thing
end function

// Connect two rooms with a closed (and optionally locked) door,
// identical from both sides.
makeDoor = function(room1, dir, room2, type, altNames, desc, key=null)
	pair = Exit.connect(room1, dir, room2)
	for door in pair
		door.type = type
		door.altNames = altNames
		door.desc = desc
		door.open = false
		door.key = key
		door.locked = (key != null)
	end for
	return pair
end function

//----------------------------------------------------------------------
// The castle
//----------------------------------------------------------------------

dungeon = makeRoom("Dungeon", "The sound of dripping water pervades" +
" this dark and damp dungeon, as is often the case in dark and damp" +
" dungeons.  Dirty water runs in through a small grate in the east" +
" wall, across the filthy floor, and out through a similar grate on" +
" the other side.  A rat watches the scene from one corner.  Chains" +
" hang from the walls, and despair hangs in the air.")

guardRoom = makeRoom("Guard Room", "At the top of a short flight of" +
" steps from the dungeon is a small guard room.  Or rather, that's" +
" what it would be if not for the extreme (and very lucky for you)" +
" paucity of guards here.  It looks like a largish closet furnished" +
" with wooden stools, coffee tables (sans coffee) and an empty weapons" +
" rack.  A steel door to the north is locked for some unfathomable" +
" reason, but an average-looking door to the west is marked 'comfort" +
" station.'")

bathroom = makeRoom("Bathroom", "For those of you who equate 'comfort" +
" station' with 'bathroom', you're much more correct than those who" +
" equate it with, say, 'hat rack.'  This is a rather unkempt lavatory:" +
" the mirror above the porcelain sink is cracked, the window in the" +
" west wall is missing, the water in the stool is murky enough to hide" +
" any beasts that lurk within, and, well, you get the picture.  This" +
" section of the castle has apparently been the victim of budget" +
" cutbacks.")

westOfCastle = makeRoom("West of Castle", "The castle looms over you" +
" to the east, where a small stream of dirty water runs out of a grate" +
" from the dungeon.  It runs towards a small run-down shack west of" +
" here.  To the north, you can see the small town, and in the other" +
" direction appears to be a forest.")

shack = makeRoom("Run-Down Shack", "You're in a small run-down shack" +
" (or did I say that already?).  The wooden walls are held together" +
" mainly with spit and sweat, except for the north wall which is held" +
" up with chewed gum.  To the east is the castle, and south lies the" +
" forest.")

//----------------------------------------------------------------------
// Things
//----------------------------------------------------------------------

key = makeThing("key", ["skeleton key"],
  "There's a skeleton key here - no pun intended.", shack)

toothbrush = makeThing("toothbrush", ["brush"],
  "You see a bright red toothbrush, hardly used.", shack)

robe = makeThing("robe", ["pocket", "pockets"],
  "The robe here has obviously seen better days.  It is as worn and" +
  " weathered as the shack where you found it, with patches and thin" +
  " spots everywhere.  It does sport a hood and some pockets, though.",
  shack, Container)
robe.capacity = 2   // the pockets hold small things only
robe.size = 3

gauntlets = makeThing("gauntlets", ["gloves", "gauntlet"],
  "It's a very old pair of cracked leather gauntlets.", guardRoom)
gauntlets.a = "a pair of"

sandwich = makeThing("sandwich", [],
  "It's an object which is trying valiantly to maintain its identity" +
  " as a sandwich.  It's not faring very well.", guardRoom)

broach = makeThing("broach", ["brooch", "sun"],
  "Looking very out of place here, a gold broach lies forlornly in the" +
  " filth.  It is in the shape of a sun, with a magnificent gold corona" +
  " and a red ruby at the center.", dungeon)

hans = makeThing("Hans", ["hans", "man", "prisoner"],
  "A scraggly, portly man is chained to an adjacent wall.  You can just" +
  " barely make out the words he is mumbling: 'Yusta shtinkin" +
  " shpeedentickit, dat's all it vas...'", dungeon)
hans.a = ""
hans.fullName = "Hans"
hans.descInRoom = "A scraggly, portly man is chained to the wall."
hans.canGet = function
	printWrap "Hans is chained to the wall.  Also, he's heavier than he looks, and he looks pretty heavy."
	return false
end function

//----------------------------------------------------------------------
// Exits
//----------------------------------------------------------------------

makeDoor dungeon, "north", guardRoom, "heavy wooden door", ["door", "wooden door"],
  "It's a heavy wooden door, with iron bands and a stout lock.", key

makeDoor guardRoom, "west", bathroom, "door", ["door"],
  "An average-looking door marked 'comfort station.'"

// the grate is too small for Hans, but just right for a skeleton
grates = Exit.connect(dungeon, "west", westOfCastle, "east")
for g in grates
	g.type = "grate"
	g.altNames = ["grate"]
	g.desc = "It's a small iron grate where the dirty water runs through."
	g.successMsg = "You squeeze your bony frame through the grate."
end for

// the bathroom window is missing, so you can climb out (but not back in)
window = new Exit
window.name = "west"
window.type = "window"
window.altNames = ["window"]
window.desc = "The window is missing.  Not broken; missing."
window.dest = westOfCastle
window.successMsg = "You climb out through the empty window frame and drop to the ground."
window.descInRoom = "The window to the west is missing entirely."
window.moveTo bathroom

for door in Exit.connect(westOfCastle, "west", shack)
	door.type = "rickety door"
	door.desc = "The shack's door hangs crookedly from one leather hinge."
end for

//----------------------------------------------------------------------
// The rat (a daemon: it acts after every turn)
//----------------------------------------------------------------------

rat = {}
rat.turnsWatched = 0
rat.tick = function
	if Player.location != dungeon then return
	self.turnsWatched += 1
	if self.turnsWatched % 3 == 0 then
		printWrap "The rat in the corner twitches its whiskers at you."
	end if
end function
addDaemon rat

//----------------------------------------------------------------------
// Main program
//----------------------------------------------------------------------

print
print "                            ONCE A KNIGHT"
print "                         An Interactive Fable"
print
printWrap "The first thing you are aware of is the sound of dripping" +
" water.  As your awareness increases, you see that you are in a" +
" dungeon of the worst degree.  Even worse, as you happen to look" +
" down, you find you have a bony problem.  You're a skeleton."
print
waitForReturn
print

Player.moveTo dungeon
run
