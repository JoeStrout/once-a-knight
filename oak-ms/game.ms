// Once a Knight
//
// An interactive fiction by Joe Strout, originally in Applesoft BASIC
// (mid-1980s), now being finished in MiniScript.
//
// So far: the whole map (all 55 rooms) with its plain paths, and the
// castle's things, doors and puzzles.  The rest of the puzzles and
// characters are still to come; see the design doc.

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
castleGate = makeRoom("Castle Gate", strings.castleGateDesc)

//----------------------------------------------------------------------
// The rest of the map.  The comment on each room gives its number in
// the original game and the design doc.
//----------------------------------------------------------------------

// Town
tavern = makeRoom("Tavern", strings.tavernDesc)                       // 7
southEnd = makeRoom("South End of Town", strings.southEndDesc)        // 8
ronCompany = makeRoom("Ron Company", strings.ronCompanyDesc)          // 9
inTown = makeRoom("In Town", strings.inTownDesc)                      // 10
umbrellaShop = makeRoom("Umbrella Shop", strings.umbrellaShopDesc)    // 11
charmShop = makeRoom("Charmz-R-Us", strings.charmShopDesc)            // 12
uptown = makeRoom("In Town", "")                                      // 13
mcSlop = makeRoom("McSlop", strings.mcSlopDesc)                       // 14
northEnd = makeRoom("North End of Town", strings.northEndDesc)        // 15
hotelRoom = makeRoom("Happy Hotel", strings.hotelRoomDesc)            // 16
edgeOfWorld = makeRoom("Edge of World", strings.edgeOfWorldDesc)      // 17

// uptown names the charm shop, whose name will change as you come and go
uptown.desc = function
	return strings.uptownDesc.replace("{store}", charmShop.name)
end function

// Grasslands
grasslandsNearTown = makeRoom("Grasslands Near Town", strings.grasslandsNearTownDesc)       // 18
grasslandsBreeze = makeRoom("Grasslands", strings.grasslandsBreezeDesc)                     // 19
grasslandsWind = makeRoom("Grasslands", strings.grasslandsWindDesc)                         // 20
grasslandsNearPalace = makeRoom("Grasslands Near Palace", strings.grasslandsNearPalaceDesc) // 21
wizardsShack = makeRoom("Wizard's Shack", strings.wizardsShackDesc)                         // 22

// Forest and jungle
edgeOfForest = makeRoom("Edge of Forest", strings.edgeOfForestDesc)   // 23
forestPath = makeRoom("Forest Path", strings.forestPathDesc)          // 24
forkInPath = makeRoom("Fork in Path", strings.forkInPathDesc)         // 25
jungleVines = makeRoom("Jungle Path", strings.jungleVinesDesc)        // 26
jungleNarrow = makeRoom("Jungle Path", strings.jungleNarrowDesc)      // 27
deadEnd = makeRoom("Dead End", strings.deadEndDesc)                   // 28
forestGloom = makeRoom("Forest Path", strings.forestGloomDesc)        // 29
pit = makeRoom("In the Pit", strings.pitDesc)                         // 30
anotherFork = makeRoom("Another Fork", strings.anotherForkDesc)       // 31
village = makeRoom("Tribal Village", strings.villageDesc)             // 32
thickJungle = makeRoom("Jungle Path", strings.thickJungleDesc)        // 33
persontrap = makeRoom("Persontrap", strings.persontrapDesc)           // 34
flowerPath = makeRoom("Jungle Path", strings.flowerPathDesc)          // 35
treeBase = makeRoom("Base of Tree Cave", strings.treeBaseDesc)        // 36
inTree = makeRoom("In the Tree", strings.inTreeDesc)                  // 37
dragonsDen = makeRoom("Dragon's Den", strings.dragonsDenDesc)         // 38
grassyPath = makeRoom("Jungle Path", strings.grassyPathDesc)          // 55

// Hills and mountains
foothills = makeRoom("Foothills", strings.foothillsDesc)              // 39
hillsBelowCave = makeRoom("Hills", strings.hillsBelowCaveDesc)        // 40
midHills = makeRoom("Hills", strings.midHillsDesc)                    // 41
fissure = makeRoom("Hills", strings.fissureDesc)                      // 42
cliffBase = makeRoom("Base of a Cliff", strings.cliffBaseDesc)        // 43
hotelBack = makeRoom("Hills", strings.hotelBackDesc)                  // 44
caveEntrance = makeRoom("Cave Entrance", strings.caveEntranceDesc)    // 45
gnomeShaft = makeRoom("Gnome Shaft", strings.gnomeShaftDesc)          // 46
volcano = makeRoom("Volcano", strings.volcanoDesc)                    // 47
magma = makeRoom("In the Magma", strings.magmaDesc)                   // 48
magmaWest = makeRoom("Still in the Magma", strings.magmaWestDesc)     // 49
mountainTop = makeRoom("Mountain Top", strings.mountainTopDesc)       // 50
cave = makeRoom("Cave", strings.caveDesc)                             // 54

// The spaceship
locker = makeRoom("Locker", strings.lockerDesc)                       // 51
corridor = makeRoom("Corridor", strings.corridorDesc)                 // 52
transporterRoom = makeRoom("Transporter Room", strings.transporterRoomDesc) // 53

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

// The hotel's front door, where the clerk turns you away
hotelDoor = new Exit
hotelDoor.name = "east"
hotelDoor.type = "front door"
hotelDoor.altNames = ["hotel", "happy hotel"]
hotelDoor.desc = "The front door of the Happy Hotel."
hotelDoor.dest = null
hotelDoor.failureMsg = strings.hotelNoVacancy
hotelDoor.moveTo northEnd

// Everything else is plain paths, one way each (the map has a few
// paths you can't retrace).  addExits room, {dir: room, ...}
addExits = function(room, exits)
	for kv in exits
		Exit.oneWay room, kv.key, kv.value
	end for
end function

addExits westOfCastle, {"n":castleGate, "ne":castleGate, "s":edgeOfForest, "sw":edgeOfForest}
addExits shack, {"s":edgeOfForest}
addExits castleGate, {"n":southEnd, "e":foothills, "w":westOfCastle,
  "ne":midHills, "sw":westOfCastle, "nw":grasslandsBreeze}

// Town
addExits tavern, {"e":southEnd}
addExits southEnd, {"n":inTown, "e":ronCompany, "s":castleGate, "w":tavern, "sw":westOfCastle}
addExits ronCompany, {"w":southEnd}
addExits inTown, {"n":uptown, "e":umbrellaShop, "s":southEnd, "w":grasslandsNearTown}
addExits umbrellaShop, {"w":inTown}
addExits charmShop, {"e":uptown}
addExits uptown, {"n":northEnd, "e":mcSlop, "s":inTown, "w":charmShop}
addExits mcSlop, {"w":uptown}
addExits northEnd, {"n":edgeOfWorld, "s":uptown}
addExits hotelRoom, {"e":hotelBack, "w":northEnd}
addExits edgeOfWorld, {"s":northEnd}

// Grasslands (the gale at 21 should blow you back, until it's calmed)
addExits grasslandsNearTown, {"e":inTown, "w":grasslandsBreeze}
addExits grasslandsBreeze, {"e":grasslandsNearTown, "w":grasslandsWind}
addExits grasslandsWind, {"e":grasslandsBreeze, "w":grasslandsNearPalace}
addExits grasslandsNearPalace, {"e":grasslandsWind, "w":wizardsShack}
addExits wizardsShack, {"e":grasslandsNearPalace}

// Forest and jungle.  Not yet: 29 SE into the pit (30), and 33 E into
// the persontrap (34), which have no way out without their puzzles;
// 29 to 55 opens only after the pit.  So 31-38 and 55 are cut off.
addExits edgeOfForest, {"n":shack, "s":forestPath, "ne":westOfCastle}
addExits forestPath, {"n":edgeOfForest, "se":forkInPath}
addExits forkInPath, {"e":forestGloom, "s":jungleVines, "nw":forestPath}
addExits jungleVines, {"n":forkInPath, "sw":jungleNarrow}
addExits jungleNarrow, {"ne":jungleVines, "nw":deadEnd}
addExits deadEnd, {"se":jungleNarrow}
addExits forestGloom, {"w":forkInPath}
addExits grassyPath, {"e":anotherFork, "nw":forestGloom}
addExits anotherFork, {"e":village, "w":grassyPath, "se":thickJungle}
addExits village, {"w":anotherFork}
addExits thickJungle, {"nw":anotherFork}
addExits flowerPath, {"n":thickJungle, "w":treeBase}
addExits treeBase, {"n":dragonsDen, "e":flowerPath, "u":inTree}
addExits inTree, {"d":treeBase}
addExits dragonsDen, {"s":treeBase}

// Hills and mountains.  The volcano (47-49) and mountain top (50) have
// no way in yet.
addExits foothills, {"e":hillsBelowCave, "w":castleGate, "ne":midHills}
addExits hillsBelowCave, {"w":foothills, "u":caveEntrance}
addExits midHills, {"n":fissure, "sw":foothills}
addExits fissure, {"s":midHills, "ne":cliffBase}
addExits cliffBase, {"n":cave, "w":hotelBack, "sw":fissure}
addExits hotelBack, {"e":cliffBase, "w":hotelRoom}
addExits cave, {"s":cliffBase}
addExits caveEntrance, {"e":gnomeShaft, "d":hillsBelowCave}
addExits gnomeShaft, {"w":caveEntrance}
addExits volcano, {"d":magma}
addExits magma, {"w":magmaWest, "u":volcano}
addExits magmaWest, {"e":magma, "w":fissure}
addExits mountainTop, {"d":midHills}

// The spaceship, reached only by transporter (its platform, north in
// 53, should beam you back down)
addExits locker, {"e":corridor}
addExits corridor, {"e":transporterRoom, "w":locker}
addExits transporterRoom, {"w":corridor}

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
