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

addVerbs ["free", "release", "unchain"], true

// failed commands and "*" comments go to playtest-log.txt in the project
enableLog file.child(env.MS_SCRIPT_DIR, "../playtest-log.txt")

// the longer text (descriptions and such) lives in strings.txt
strings = loadStrings(file.child(env.MS_SCRIPT_DIR, "strings.txt"))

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

dungeon = makeRoom("Dungeon", strings.dungeonDesc)
guardRoom = makeRoom("Guard Room", strings.guardRoomDesc)
bathroom = makeRoom("Bathroom", strings.bathroomDesc)
westOfCastle = makeRoom("West of Castle", strings.westOfCastleDesc)
shack = makeRoom("Run-Down Shack", strings.shackDesc)

//----------------------------------------------------------------------
// Things
//----------------------------------------------------------------------

key = makeThing("key", ["skeleton key"], strings.keyDesc, shack)
toothbrush = makeThing("toothbrush", ["brush"], strings.toothbrushDesc, shack)

robe = makeThing("robe", ["pocket", "pockets"], strings.robeDesc, shack, Container)
robe.capacity = 2   // the pockets hold small things only
robe.size = 3

gauntlets = makeThing("gauntlets", ["gloves", "gauntlet"], strings.gauntletsDesc, guardRoom)
gauntlets.a = "a pair of"

sandwich = makeThing("sandwich", [], strings.sandwichDesc, guardRoom)

// the broach starts out hidden in the trash, until you search it
trash = makeThing("pile of trash", ["trash", "pile", "filth", "garbage",
  "refuse", "straw"], strings.trashDesc, dungeon)
trash.canGet = function
	printWrap strings.trashNoGet
	return false
end function

broach = makeThing("broach", ["brooch", "sun", "gold broach"], strings.broachDesc, null)
broach.descInRoom = strings.broachInRoom
trash.hide broach

rat = makeThing("rat", ["rodent"], strings.ratDesc, dungeon)
rat.salient = false   // the room description mentions it
rat.canGet = function
	printWrap strings.ratNoGet
	return false
end function

shackles = makeThing("shackles", ["shackle", "chains", "chain", "manacles",
  "irons"], "", dungeon)
shackles.salient = false
shackles.a = "some"
shackles.desc = function
	if hans.isFree then return "The empty shackles dangle from the wall."
	return "Rusty iron shackles hold Hans to the wall.  Each has a keyhole."
end function
shackles.canGet = function
	printWrap "They're bolted to the wall."
	return false
end function

hans = makeThing("Hans", ["hans", "man", "prisoner"], "", dungeon)
hans.a = ""
hans.fullName = "Hans"
hans.isFree = false
hans.spoken = false   // has the player said anything to him yet?
hans.desc = function
	if self.isFree then return strings.hansDescFree
	return strings.hansDescChained
end function
hans.descInRoom = function
	if self.isFree then return "Hans is here, keeping close to you."
	return "A scraggly, portly man is chained to the wall."
end function
hans.canGet = function
	if self.isFree then
		printWrap "Hans is heavier than he looks, and he looks pretty heavy."
	else
		printWrap strings.hansNoGetChained
	end if
	return false
end function

// free Hans, using tool (or the key you're holding, if tool is null)
hans.free = function(tool)
	if self.isFree then
		printWrap "Hans is already free."
	else if tool != null and tool != key then
		printWrap "That doesn't fit the shackles."
	else if key.location != Player then
		printWrap "You don't have a key for his shackles!"
	else
		if tool == null then printWrap "(with the key)"
		self.isFree = true
		printWrap strings.hansFreed
	end if
end function
hans.useWith = function(tool)
	if tool != key then return false
	self.free tool
	return true
end function
shackles.useWith = function(tool)
	hans.free tool
	return true
end function

// "free hans", "unlock hans", "unlock shackles with key", etc.
freeHandler = function(cmd, pass)
	for verb in ["free", "release", "unchain", "unlock", "open"]
		objs = matchPrep(verb, "with", cmd)
		if objs and self.isCalled(objs[0]) then
			state.it = objs[0]
			tool = Player.findObj(objs[1], true)
			if tool then hans.free tool else printWrap "You don't have any " + objs[1] + "."
			return true
		end if
		if verb == "open" and self == hans then continue
		if self.matches(verb, cmd) then
			hans.free null
			return true
		end if
	end for
	if self.matches("lock", cmd) or matchPrep("lock", "with", cmd) then
		printWrap "Hans would never forgive you."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
hans.handleCommand = @freeHandler
shackles.handleCommand = @freeHandler

// Hans reacts when you speak
hans.hear = function(said)
	if not self.spoken then
		self.spoken = true
		printWrap strings.hansFirstHears
		return
	end if
	replies = [
	  "'Ja, ja,' Hans mumbles, nodding vaguely.",
	  "Hans scratches his beard.  'Vatever you shay.'",
	  "'Und I vas only going sixty-two!' Hans protests to nobody in particular.",
	  "Hans gives you a wobbly smile and edges a little farther away."]
	printWrap replies[floor(rnd * replies.len)]
end function

// Once free, Hans follows you, except through the grate
hans.tick = function
	if not self.isFree or self.location == Player.location then return
	if state.lastExit == null or state.lastExit.location != self.location then return
	if state.lastExit.type == "grate" then
		printWrap "Hans exclaims, 'Hey- dat graten's too shmall for mein boden!'"
	else
		self.moveTo Player.location
		printWrap "Hans follows faithfully."
	end if
end function
addDaemon hans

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
printWrap strings.intro
print
waitForReturn
print

Player.moveTo dungeon
run
