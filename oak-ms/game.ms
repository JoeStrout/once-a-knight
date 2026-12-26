// Once a Knight
//
// An interactive fiction by Joe Strout, originally in Applesoft BASIC
// (mid-1980s), now being finished in MiniScript.
//
// So far: the whole map (all 55 rooms) with its plain paths, the
// castle's things, doors and puzzles, the town's shops and people, the
// wizard, the gnomes, and the spike pit (prayer and the elixir).
// The rest of the puzzles and characters are still to come; see the
// design doc.

import "importUtil"
ensureImport "textAdventure"
textAdventure.useGlobals
ensureImport "ui"        // status bar and sounds (Mini Micro), or a mock of them
saveLoad.ignoreKeys["ui"] = 1
saveLoad.ignoreKeys["minigame"] = 1   // (ui imports it, in Mini Micro)
textAdventure.setStyle = @ui.setStyle   // (what the library calls...
setStyle = @ui.setStyle                 // ...and what we do)

addVerbs ["free", "release", "unchain", "drink", "quaff", "sip", "taste", "donate", "tip"], true
addVerbs ["pay", "pray", "diagnose", "status", "cover", "uncover", "hold",
  "rub", "wipe", "cheat"]
addVerbs ["throw", "fling", "hurl", "lasso", "bridge", "feed", "tickle", "pet",
  "wake", "kick", "hit", "attack", "kill", "poke", "punch", "slay", "pluck", "extract"], true
addVerbs ["climb", "jump", "dive", "leap", "shout", "yell", "holler", "scream", "call"]
addVerbs ["hide", "unhide", "duck", "crawl", "come", "stand", "emerge"]
addVerbs ["clean", "scrub", "scrape", "polish", "decipher"], true
addVerbs ["answer", "reply", "respond", "recite", "whisper"]
addVerbs ["make", "build", "break", "bend", "return", "refund"], true
addVerbs ["flush"]
addVerbs ["cook", "volunteer", "apply", "assist"]   // (see buff.offeredHelp)
addVerbs ["lift", "scare", "frighten", "spook", "detach", "point", "aim", "tilt", "angle"], true
addVerbs ["heat", "warm", "cut", "chop", "saw", "pour", "catch", "scoop", "lean", "support", "prop", "brace", "raise"], true
addVerbs ["lower", "steal", "smash", "shatter", "light"], true
addVerbs ["listen", "sit", "lie", "stand", "peel", "smell", "sniff"]
for v in ["answer", "reply", "respond", "recite", "whisper"]
	speechVerbs.push v   // e.g.: "answer once a knight, forever your knight"
end for
addVerbs ["hook", "uncork", "cork", "unstopper", "stopper", "recork", "fish", "fill", "pull"], true

// CHEAT [N] gives you N gold pieces (default 20), for testing.  Set
// this to false to turn it off.
cheatsEnabled = true

// What the brooch sells for, in gold pieces.  The OAK_BROOCH_VALUE
// environment variable overrides it: 45 isn't quite enough to win without
// the McSlop mini-game (Mini Micro only), so ai_play.py can raise it.
broochValue = val(env.get("OAK_BROOCH_VALUE", "45"))

// Where we are.  In command-line MiniScript, this script is in the project's
// oak-ms folder; failed commands and "*" comments go to playtest-log.txt in
// the project, and saved games in its saves/.  In Mini Micro, we can't
// reach outside the disk this script is on: so there's no log, and saves/
// is beside the script (or if we can't write there, as on the web, saved
// games stay in memory; see saveLoad.ms).
if version.hostName == "Mini Micro" then
	gameDir = file.parent(_sourceFile)
	setSaveDir file.child(gameDir, "saves")
else
	gameDir = env.MS_SCRIPT_DIR
	enableLog file.child(gameDir, "../playtest-log.txt")
	setSaveDir file.child(gameDir, "../saves")
end if

// the longer text (descriptions and such) lives in strings.txt
strings = loadStrings(file.child(gameDir, "strings.txt"))

state.deathBanner = ["      *** YOU HAVE DIED ***", "",
  "    (And this time you're not waking up in 50 years!)"]
state.deathSummary = strings.deathSummary

//----------------------------------------------------------------------
// Helpers
//----------------------------------------------------------------------

// The game's rooms: anywhere, you can pray or diagnose yourself.
Place = new Room
// Background sound to play here: a file in the sounds folder, or null.
Place.ambience = null
Place.handleCommand = function(cmd, pass)
	words = cmd.split
	if words[0] == "pray" then
		prayer.pray cmd[4:].trim
		return true
	end if
	if cmd == "diagnose" or cmd == "status" or cmd == "diagnose me" then
		Player.diagnose
		return true
	end if
	if words[0] == "cheat" and cheatsEnabled then
		amount = 20
		if words.len > 1 then amount = val(words[1])
		Player.receive amount
		printAside "[Cheat: you now have " + moneyPhrase(Player.cash) + ".]"
		return true
	end if
	if words[0] == "hide" then
		if words.len == 1 or ["me", "myself", "under", "behind", "in"].indexOf(words[1]) != null then
			printWrap "Hiding from your problems will not solve them!"
		else
			printWrap "It's not nice to hide things from people."
		end if
		return true
	end if
	if pass == 2 and (words[0] == "make" or words[0] == "build") and words.len > 1 then
		printWrap "You haven't the tools, the materials, or the faintest idea how."
		return true
	end if
	if words[0] == "flush" then
		target = words[1:].join
		if Player.location == bathroom and (not target or stool.isCalled(target)) then
			printWrap strings.stoolFlush
		else if Player.location == hotelRoom and (not target or target == "toilet") then
			printWrap "You'd wake the whole hotel."
		else
			printWrap "There's nothing here to flush."
		end if
		return true
	end if
	if words[0] == "wait" and words.len > 1 and ["until", "till", "for"].indexOf(words[1]) != null then
		if words.indexOf("tomorrow") != null then
			printWrap "You wait.  It goes on being today."
		else
			printWrap "Time passes."
		end if
		return true
	end if
	if bodyCommand(cmd) or knockCommand(cmd) or scareCommand(cmd) then return true
	if oddCommand(cmd, pass) then return true
	if pass == 2 and self.lastResort(cmd) then return true
	if words[0] == "cover" then return coverEyes(cmd)
	if words[0] == "uncover" or isUncovering(cmd) then return uncoverEyes("uncover")
	return super.handleCommand(cmd, pass)
end function

// Commands that nothing here handled, but which deserve better than "not
// something you can climb".  The reply goes by the noun, so it does for
// scenery anywhere.
Place.lastResort = function(cmd)
	words = cmd.split
	noun = words[-1]
	objStr = match("read", cmd)
	if objStr and ["sign", "signs", "book", "books", "label", "tag", "nametag", "menu"].indexOf(noun) != null then
		obj = Player.findObj(objStr)
		if obj == null then return false
		state.it = obj.name
		obj.describe
		return true
	end if
	objStr = match(["climb", "climb up"], cmd)
	if objStr then
		obj = Player.findObj(objStr)
		if obj == null then return false
		if obj isa Exit then
			if ["mountain", "mountains", "hills", "foothills", "tree", "trees", "forest"].indexOf(noun) == null then return false
			printWrap "You'd have to go there first."
			return true
		end if
		if ["mountain", "mountains", "peak", "cliff", "face"].indexOf(noun) != null then
			if self == mountainTop then
				printWrap "You're at the top.  There isn't any more of it."
			else
				printWrap "It's much too sheer.  You'd need ropes, spikes, and a reason."
			end if
			return true
		end if
		if ["hill", "hills", "foothills", "knoll"].indexOf(noun) != null then
			printWrap "You climb one.  From the top you can see more hills, so you climb back down."
			return true
		end if
		if ["tree", "trees"].indexOf(noun) != null then
			printWrap "The lowest branch is a long way up, and there's nothing to hold on to before that."
			return true
		end if
		return false
	end if
	// the ground, where there's no such scenery; and "search shack", in it
	objStr = match(["examine", "look at"] + searchVerbs, cmd)
	if objStr and Player.findObj(objStr) == null then
		if ["ground", "floor"].indexOf(objStr) != null then
			if self == forestGloom then
				printWrap "It's too gloomy down there to make out much."
			else
				printWrap "There's nothing there that you hadn't already noticed."
			end if
			return true
		end if
		myName = plainWords(self.name)
		if objStr == myName or objStr == myName.split[-1] then
			if match(["examine", "look at"], cmd) then
				look true
			else if not self.search then
				printWrap "You find nothing of interest."
			end if
			return true
		end if
	end if
	return false
end function

// A skeleton is bound to try taking itself apart.
bodyParts = ["finger", "fingers", "hand", "hands", "arm", "arms", "leg", "legs",
  "foot", "feet", "toe", "toes", "rib", "ribs", "skull", "head", "jaw", "bone",
  "bones", "tooth", "teeth", "spine", "body"]
bodyCommand = function(cmd)
	for prep in ["in", "into", "inside"]
		objs = matchPrep(["put", "stick"], prep, cmd)
		if not objs then continue
		if ["hand", "hands", "my hand", "my hands"].indexOf(objs[0]) == null then return false
		if objs[1].split[-1][:6] != "pocket" then return false
		if Player.has(robe) then
			printWrap "You put your hands in the robe's pockets, and feel a little more casual."
			for thing in robe.contents
				printWrap "There's " + thing.fullName + " in there."
			end for
		else
			printWrap "You haven't any pockets."
		end if
		return true
	end for
	verb = cmd.split[0]
	objStr = match(["remove", "detach", "take off", "take", "get", "pull off", "pull", "break off", "break"], cmd)
	if not objStr then return false
	mine = objStr[:3] == "my "
	if mine then objStr = objStr[3:]
	if bodyParts.indexOf(objStr) == null then return false
	if not mine and verb != "detach" and Player.findObj(objStr) != null then return false
	if goals.alive or gnolan.doneWorking then
		printWrap "You went to a good deal of trouble to get all this put together.  It stays on."
	else
		printWrap strings.takeBone
	end if
	return true
end function

knockCommand = function(cmd)
	if cmd == "knock" then
		printWrap "Knock on what?"
		state.pendingVerb = "knock on"
		return true
	end if
	objStr = match(["knock on", "knock at", "knock"], cmd)
	if not objStr then return false
	obj = Player.findObj(objStr)
	if obj == null then
		printWrap "You don't see any " + objStr + " here."
		return true
	end if
	state.it = obj.name
	if obj isa Character then
		printWrap "That would be rude."
	else if obj isa Exit and obj.closeable and not obj.open then
		printWrap "You knock, politely, and wait.  Nobody comes."
	else if obj isa Exit then
		printWrap "There's nothing shut to knock on."
	else
		printWrap "Knock, knock.  You wait for somebody to ask who's there, but nobody does."
	end if
	return true
end function

scareCommand = function(cmd)
	objStr = match(["scare", "frighten", "spook"], cmd)
	if not objStr then return false
	obj = Player.findObj(objStr)
	if obj == null then
		printWrap "You don't see any " + objStr + " here."
	else
		state.it = obj.name
		Player.handleCommand "say boo", 1
		if not (obj isa Character) then
			printWrap "The " + obj.name + " " + ["is", "are"][obj.plural == true] + " unmoved."
		end if
	end if
	return true
end function

// Is this whisky (as in POUR WHISKY, FILL GLASS WITH WHISKY)?  If so, say
// why you can't have any, and return true.
pourWhisky = function(name)
	if ["whisky", "whiskey", "scotch", "flask", "tin flask"].indexOf(name) == null then return false
	if flask.stolen then
		printWrap guard.named("It's empty.  Cliff saw to that.")
	else if Player.location == castleGate then
		printWrap guard.named("That's Cliff's.  He's not the sharing sort.")
	else
		printWrap "You haven't any whisky."
	end if
	return true
end function

// What there is to hear, where the scenery doesn't say it
listenCommand = function(objStr)
	here = Player.location
	soundNames = ["hissing", "noises", "drum", "music", "footsteps"]
	if objStr then
		obj = Player.findObj(objStr)
		if obj == null then
			printWrap "You don't hear any " + objStr + " here."
			return
		end if
		state.it = obj.name
		isSound = false
		for name in soundNames
			if obj.isCalled(name) then isSound = true
		end for
		if isSound and obj != serpent then
			obj.describe
			return
		end if
		if obj isa Character and obj != dragon and obj != serpent then
			printWrap obj.capName + " isn't saying anything just now."
			return
		end if
		if [dragon, serpent, treeDragon, gale].indexOf(obj) == null then
			printWrap "It isn't saying anything."
			return
		end if
	end if
	if here == inTree or here == dragonsDen then
		printWrap "The dragon is snoring."
	else if here == deadEnd then
		printWrap "Hiss."
	else if here == dungeon then
		printWrap "Drip.  Drip.  Drip."
	else if here == caveEntrance or here == gnomeShaft then
		printWrap "You hear clanking, mostly, and now and then a small explosion."
	else if here == grasslandsNearPalace and gale.calm < 2 then
		printWrap "You can't hear anything over the wind."
	else
		for name in soundNames
			obj = here.contentNamed(name)
			if obj == null or obj isa Exit then continue
			obj.describe
			return
		end for
		printWrap "You listen carefully.  Nothing out of the ordinary."
	end if
end function

// Odds and ends playtesters have tried, which deserve an answer of their
// own.  Return true if handled.
oddCommand = function(cmd, pass)
	words = cmd.split
	verb = words[0]
	rest = words[1:].join
	if verb == "listen" then
		if rest[:3] == "to " then rest = rest[3:]
		listenCommand rest
		return true
	end if
	objStr = match(["close", "shut", "open"], cmd)
	if objStr == "eyes" or objStr == "my eyes" then
		if verb == "open" then
			printWrap "They're as open as they get."
		else if Player.hasSkin then
			printWrap "You shut them, but you can't see where you're going like that, so you open them again."
		else
			printWrap "You'd need eyelids."
		end if
		return true
	end if
	objStr = match(["remove", "take off", "doff", "peel off", "peel"], cmd)
	if objStr and Player.hasSkin and ["skin", "my skin", "tan skin"].indexOf(objStr) != null then
		printWrap "It closed permanently, without a seam.  It's yours for good."
		return true
	end if
	if verb == "pick" and words.len > 1 and ["lock", "keyhole", "stout lock"].indexOf(rest.split(" with ")[0]) != null then
		lockHere = Player.findObj("lock") != null
		for item in Player.location.contents
			if item isa Exit and item.key != null then lockHere = true
		end for
		if lockHere then
			printWrap "You poke about in the keyhole for a while.  Nothing clicks but you."
		else
			printWrap "You don't see any lock here."
		end if
		return true
	end if
	if verb == "catch" and rest then
		parts = matchPrep("catch", "with", cmd)
		if not parts then parts = matchPrep("catch", "in", cmd)
		if parts then rest = parts[0]
		if parts and refEquals(Player.findObj(rest), gale) and bottle.isCalled(parts[1]) and Player.has(bottle) then
			return bottle.handleCommand("fill bottle", 1)
		end if
		return Player.handleCommand("get " + rest, pass)
	end if
	if pass != 2 then return false

	if verb == "sit" or verb == "lie" or verb == "stand" or match(["climb on", "climb onto", "step on"], cmd) then
		objStr = match(["stand on top of", "stand on", "stand in", "sit on", "sit in", "sit down on", "sit at", "lie on",
		  "lie down on", "lie in", "climb on", "climb onto", "step on"], cmd)
		if not objStr then
			if verb == "climb" or verb == "step" then return false
			if verb == "stand" then
				printWrap "You're standing already."
			else
				printWrap "You take the weight off your feet for a moment, then get up again."
			end if
			return true
		end if
		obj = Player.findObj(objStr)
		if obj == null then
			printWrap "You don't see any " + objStr + " here."
		else if obj isa Character then
			printWrap "That's no way to make friends."
		else if obj.heavy and Player.location == pit then
			printWrap "You're impaled.  Standing on things will have to wait."
		else if obj.heavy and Player.location == persontrap then
			printWrap "That brings you about a foot nearer the rim, which leaves nine."
		else if obj.heavy then
			printWrap "You stand on it for a while.  You're a few inches taller, and no better off."
		else
			printWrap "You'd only have to get down again."
		end if
		return true
	end if
	// propping things up, mostly with a rock
	parts = matchPrep(["lean", "put", "prop", "prop up"], "against", cmd)
	if not parts then
		parts = matchPrep(["support", "prop", "prop up", "brace", "hold up"], "with", cmd)
		if parts then parts = [parts[1], parts[0]]
	end if
	if parts then
		for name in parts
			if Player.findObj(name) != null then continue
			printWrap "You don't see any " + name + " here."
			return true
		end for
		if Player.location == shack then
			printWrap strings.gumSeniority
		else
			printWrap "You try it.  Neither one seems any better for the company."
		end if
		return true
	end if
	for prep in ["across", "over"]
		parts = matchPrep(["put", "lay", "place"], prep, cmd)
		if not parts then continue
		obj = Player.findObj(parts[0], true)
		if obj == null or not obj.heavy or Player.findObj(parts[1]) == null then continue
		printWrap "It isn't nearly long enough."
		return true
	end for
	if (verb == "cut" or verb == "chop" or verb == "saw") and rest then
		objStr = rest.split(" with ")[0]
		obj = Player.findObj(objStr)
		if obj == null then
			printWrap "You don't see any " + objStr + " here."
		else if obj isa Character then
			printWrap "Things haven't come to that."
		else
			printWrap "You saw away at it for a while, and give up.  It hasn't noticed."
		end if
		return true
	end if
	if verb == "pour" and rest then
		objStr = rest
		for prep in ["in", "into", "on", "onto", "over", "out"]
			parts = (rest + " ").split(" " + prep + " ")
			if parts.len > 1 then objStr = parts[0]
		end for
		if pourWhisky(objStr) then return true
		if Player.findObj(objStr) == null then
			printWrap "You don't see any " + objStr + " here."
		else
			printWrap "You'd only have to mop it up."
		end if
		return true
	end if
	if (verb == "lower" or verb == "raise") and rest then
		if Player.findObj(rest) == null then
			printWrap "You don't see any " + rest + " here."
		else
			printWrap "It's fine at the height it is."
		end if
		return true
	end if
	if verb == "light" and rest then
		parts = rest.split(" with ")
		objStr = parts[0]
		tool = null
		if parts.len > 1 then tool = Player.findObj(parts[1], true)
		if Player.findObj(objStr) == null then
			printWrap "You don't see any " + objStr + " here."
		else if parts.len > 1 and (tool == null or not Player.has(tool)) then
			printWrap "You don't have any " + parts[1] + "."
		else if Player.has(flame) then
			printWrap "You wave the flame about.  Everything looks much as it did, only oranger."
		else
			printWrap "You can see it well enough as it is."
		end if
		return true
	end if
	if ["throw", "fling", "hurl"].indexOf(verb) != null then
		parts = throwParse(cmd, throwVerbs)
		if parts and parts[1] then
			obj = Player.findObj(parts[0], true)
			if obj != null and Player.has(obj) and Player.findObj(parts[1]) != null then
				printWrap "You take careful aim, remember what your aim is like, and think better of it."
				return true
			end if
		end if
	end if
	if (verb == "heat" or verb == "warm") and rest then
		if rest[:3] == "up " then rest = rest[3:]
		objStr = rest.split(" with ")[0]
		if Player.findObj(objStr) == null then
			printWrap "You don't see any " + objStr + " here."
		else
			printWrap "It's warm enough where it is."
		end if
		return true
	end if
	return false
end function

Thing.coversEyes = false   // can you cover your eyes with it (and not see)?

// Make a room with the given name and description.
makeRoom = function(name, desc)
	room = new Place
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
dungeon.ambience = "drip.wav"
guardRoom = makeRoom("Guard Room", strings.guardRoomDesc)
bathroom = makeRoom("Bathroom", strings.bathroomDesc)
westOfCastle = makeRoom("West of Castle", strings.westOfCastleDesc)
shack = makeRoom("Run-Down Shack", strings.shackDesc)
castleGate = makeRoom("Castle Gate", strings.castleGateDesc)
// (new: the inner castle, past Cliff, for the ending)
courtyard = makeRoom("Castle Courtyard", strings.courtyardDesc)       // 56
castleHall = makeRoom("Castle Hall", strings.castleHallDesc)          // 57
mechRoom = makeRoom("Mechanical Room", strings.mechRoomDesc)          // 58
sleepChamber = makeRoom("Sleep Chamber", "")                          // 59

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
rusShop = makeRoom("Charmz-R-Us", strings.rusShopDesc)               // 12
uptown = makeRoom("In Town", "")                                      // 13
mcSlop = makeRoom("McSlop", strings.mcSlopDesc)                       // 14
northEnd = makeRoom("North End of Town", strings.northEndDesc)        // 15
hotelRoom = makeRoom("Happy Hotel", strings.hotelRoomDesc)            // 16
edgeOfWorld = makeRoom("Edge of World", strings.edgeOfWorldDesc)      // 17

// uptown names the -R-Us store, whose name changes as you come and go
uptown.desc = function
	return strings.uptownDesc.replace("{store}", rusShop.name)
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

skeletonKey = makeThing("key", ["skeleton key"], strings.keyDesc, shack)
toothbrush = makeThing("toothbrush", ["brush"], strings.toothbrushDesc, shack)

robe = makeThing("robe", ["pocket", "pockets", "hood"], strings.robeDesc, shack, Container)
robe.capacity = 2   // the pockets hold small things only
robe.size = 3
robe.wearable = true   // and its hood hides your skull from the guard
robe.coversEyes = true

robe.handleCommand = function(cmd, pass)
	if ["pull hood up", "pull up hood", "put hood up", "put up hood", "raise hood", "hood up"].indexOf(cmd) != null then
		state.it = self.name
		if self.worn then
			printWrap "The hood's up already."
		else
			Player.wearCommand "wear robe"
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

gauntlets = makeThing("gauntlets", ["gloves", "gauntlet"], strings.gauntletsDesc, guardRoom)
gauntlets.a = "a pair of"
gauntlets.plural = true
gauntlets.wearable = true
gauntlets.coversEyes = true

sandwich = makeThing("sandwich", [], strings.sandwichDesc, guardRoom)

// the brooch starts out hidden in the trash, until you search it
trash = makeThing("pile of trash", ["trash", "pile", "filth", "garbage",
  "refuse", "straw", "bone", "bones", "gnawed bone", "gnawed bones"], strings.trashDesc, dungeon)
trash.handleCommand = function(cmd, pass)
	objs = matchPrep(["get", "take", "pick up"], "from", cmd)
	if objs and self.isCalled(objs[1]) and self.isCalled(objs[0]) then
		self.canGet
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
trash.canGet = function
	printWrap strings.trashNoGet
	return false
end function

brooch = makeThing("brooch", ["broach", "sun", "gold brooch", "gold broach"], strings.broochDesc, null)
brooch.descInRoom = strings.broochInRoom
brooch.desc = function
	if goals.alive then return strings.broochDesc + "  " + strings.broochRecall
	return strings.broochDesc
end function
brooch.handleCommand = function(cmd, pass)
	if self.matches("read", cmd) then
		self.describe
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
trash.hide brooch

// The knight's verse, scratched into the wall under the grime: its
// last line is the promise the Baroness is waiting to hear.
dungeonWall = makeThing("wall", ["walls", "grime", "stone", "scratches",
  "scratching", "verse", "writing", "letters", "inscription"], strings.dungeonWallDesc, dungeon)
dungeonWall.salient = false
dungeonWall.canGet = function
	printWrap "It's holding up the castle."
	return false
end function
dungeonWall.cleaned = false
dungeonWall.desc = function
	if self.cleaned then return strings.dungeonVerse
	return strings.dungeonWallDesc
end function
dungeonWall.readVerse = function
	if not self.cleaned then printWrap strings.dungeonVerseClean
	self.cleaned = true
	s = strings.dungeonVerse
	if goals.alive then s += "  " + strings.dungeonVerseRecall
	printWrap s
end function
dungeonWall.search = function
	self.readVerse
	return true
end function
dungeonWall.handleCommand = function(cmd, pass)
	objStr = match(["look at", "look", "examine"], cmd)
	if objStr != null and ["scratches", "scratching", "verse", "writing",
	  "letters", "inscription"].indexOf(objStr) != null then
		state.it = objStr
		self.readVerse
		return true
	end if
	if self.matches(["read", "clean", "wipe", "rub", "scrub", "scrape",
	  "polish", "decipher"], cmd) then
		self.readVerse
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

rat = makeThing("rat", ["rodent"], strings.ratDesc, dungeon)
rat.salient = false   // the room description mentions it
rat.canGet = function
	printWrap strings.ratNoGet
	return false
end function
rat.contain = function(obj)
	printWrap "The rat sniffs at the " + obj.name + ", and backs away.  You wouldn't have thought a rat had standards."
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

hans = makeThing("Hans", ["hans", "man", "prisoner"], "", dungeon, Character)
hans.a = ""
hans.isFree = false
hans.spoken = false   // has the player said anything to him yet?
hans.desc = function
	if self.isFree then return strings.hansDescFree
	return strings.hansDescChained
end function
hans.descInRoom = function
	if not self.isFree then return "A scraggly, portly man is chained to the wall."
	if self.following then return "Hans is here, keeping close to you."
	return "Hans is sitting here, waiting for you."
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
	else if tool != null and tool != skeletonKey then
		printWrap "That doesn't fit the shackles."
	else if skeletonKey.location != Player then
		printWrap "You don't have a key for his shackles!"
	else
		if tool == null then printAside "(with the key)"
		self.isFree = true
		self.following = true
		self.spoken = true   // (too late to be startled by you)
		printWrap strings.hansFreed
	end if
end function
hans.useWith = function(tool)
	if tool != skeletonKey then return false
	self.free tool
	return true
end function
shackles.useWith = function(tool)
	hans.free tool
	return true
end function

// "free hans", "unlock hans", "unlock shackles with key", etc.
freeHandler = function(cmd, pass)
	if self == hans and self.partCommand(cmd) then return true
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
// Hans's hat and beard, which go where he goes
hans.partCommand = function(cmd)
	parts = {"hat":"hat", "ratty hat":"hat", "old hat":"hat", "ratty old hat":"hat",
	  "otto":"hat", "beard":"beard", "tangled beard":"beard"}
	for verb in ["examine", "look at", "look in", "look inside", "look under", "look", "search", "get", "take", "pick up", "pull"]
		objStr = match(verb, cmd)
		if objStr == null then continue
		part = parts.get(plainWords(objStr).replace("hanss ", "").replace("hans ", ""), null)
		if part == null then return false
		state.it = part
		looking = ["examine", "look at", "look in", "look inside", "look under", "look", "search"].indexOf(verb) != null
		if part == "hat" and looking then
			printWrap strings.hansHatDesc
		else if part == "hat" then
			printWrap "Hans claps a hand on top of his hat.  ""Zis is mein hat!"""
		else if looking then
			printWrap strings.hansBeardDesc
		else
			printWrap "It's attached to Hans, and Hans is attached to it."
		end if
		return true
	end for
	return false
end function
hans.handleCommand = @freeHandler
shackles.handleCommand = @freeHandler

// Asked for help in the spike pit, Hans tries.  It's no use, and he has
// no better ideas.
hans.pitHelps = 0
hans.helpInPit = function(said)
	if not self.spoken or self.location != pit or Player.location != pit then return false
	words = plainWords(said).split
	fetching = words.indexOf("help") != null and (words.indexOf("get") != null or
	  words.indexOf("go") != null or words.indexOf("find") != null or words.indexOf("fetch") != null or words.indexOf("bring") != null)
	if words.indexOf("climb") != null or words.indexOf("wall") != null or words.indexOf("walls") != null or fetching then
		printWrap strings.hansPitClimb
		return true
	end if
	asked = false
	for w in words
		if ["help", "pull", "push", "lift", "get", "free", "out", "up", "off", "spike",
		  "spikes", "carry", "save", "rescue", "climb"].indexOf(w) != null then asked = true
	end for
	if not asked then return false
	self.pitHelps += 1
	if self.pitHelps == 1 then
		printWrap strings.hansPitHelp1
	else if self.pitHelps % 2 == 0 then
		printWrap strings.hansPitHelp2
	else
		printWrap strings.hansPitHelp3
	end if
	return true
end function

// Hans reacts when you speak
hans.hear = function(said)
	if said != null and self.helpInPit(said) then return
	if not self.spoken then
		self.spoken = true
		printWrap strings.hansFirstHears
		return
	end if
	replies = [
	  """Ja, ja,"" Hans mumbles, nodding vaguely.",
	  "Hans scratches his beard.  ""Vatever you shay.""",
	  """Und I vas only going sixty-two!"" Hans protests to nobody in particular.",
	  "Hans gives you a wobbly smile and edges a little farther away."]
	printWrap replies[floor(rnd * replies.len)]
end function
hans.talk = function(said=null)
	self.hear said
end function

// "Hans, wait" leaves him where he is; "Hans, follow me" brings him
// along again.  (Also "tell Hans to wait", or say "wait" near him.)
hans.stay = function
	if not self.isFree then return """Vait?  Vat else can I do?"" Hans rattles his chains."
	if not self.following then return """I am vaiting, I am vaiting,"" Hans says."
	self.following = false
	return """Ja, I vait here,"" Hans says, and plops himself down where he stands."
end function
hans.come = function
	if not self.isFree then return "Hans rattles his chains meaningfully."
	if self.following then return """Ja, ja, I am right behind you!  Vere else vould I be?"" Hans says."
	self.following = true
	return """Ja, I come!"" Hans says, heaving himself to his feet."
end function
hans.addSpeech ["wait", "stay", "sit"], function
	return hans.stay
end function
hans.addSpeech ["follow", "come", "come on", "come along", "lets go"], function
	return hans.come
end function
hans.addSpeech ["hat", "ratty hat", "old hat", "otto"], function
	if not hans.spoken then
		hans.hear null
		return null
	end if
	return strings.hansHatTalk
end function
hans.distracting = false   // keeping Cliff busy (see guard.tick)
hans.order = function(order)
	if not self.spoken then self.hear order   // (startled, the first time)
	if self.helpInPit(order) then return
	words = plainWords(order).split
	if guard.namedIn(order) and ["talk", "speak", "chat", "distract",
	  "argue", "tell", "show", "ask", "keep", "bother"].indexOf(words[0]) != null then
		self.distract
		return
	end if
	if self.topicIn(order) then
		self.respondTo order
		return
	end if
	if Player.location == shack and self.location == shack and (words.indexOf("gum") != null or words.indexOf("wall") != null) then
		printWrap strings.hansGum
		return
	end if
	verb = ""
	if words then verb = words[0]
	going = directions.indexOf(verb) != null or ["go", "walk", "run", "scout", "explore", "enter", "climb"].indexOf(verb) != null
	taking = ["take", "get", "grab", "steal", "fetch", "carry", "hold"].indexOf(verb) != null
	if (going or taking) and not self.isFree then
		printWrap "Hans rattles his chains meaningfully."
	else if going and self.following then
		printWrap strings.hansWontScout
	else if going then
		printWrap """You told me to vait,"" says Hans.  ""I am vaiting."""
	else if taking and self.location == castleGate and not flask.stolen and flask.isCalled(plainWords(words[1:].join.split(" from ")[0])) then
		printWrap guard.named(strings.hansNoThief)
	else if taking then
		printWrap """I haff only two hands,"" says Hans, ""und zey are both busy being mine."""
	else
		printWrap """Ach, I am not your butler,"" Hans grumbles."
	end if
end function
// "Hans, talk to the guard": he argues about his ticket for a while.
hans.distract = function
	if not self.isFree then
		printWrap "Hans rattles his chains meaningfully."
	else if guard.location != self.location then
		printWrap """Vat guard?"" says Hans, looking around."
	else if self.distracting then
		printWrap guard.named("Hans is already giving Cliff a piece of his mind.")
	else
		printWrap guard.named(strings.hansDistracts)
		self.distracting = true
		guard.distractedUntil = state.turns + 3
	end if
end function
hans.dontKnow = function(topic)
	self.hear topic
end function

// Once free, Hans follows you, except through the grate
hans.followMsg = function
	if refEquals(state.lastExit, pitWay) and self.location == pit then
		return "Hans tumbles in after you, and by some miracle lands between the spikes."
	end if
	// say so every time at first, then only now and then
	self.follows += 1
	if self.follows <= 6 then return "Hans follows faithfully."
	if self.follows % 5 != 0 then return ""
	return self.followMsgs[(self.follows / 5) % self.followMsgs.len]
end function
hans.follows = 0
hans.followMsgs = ["Hans follows faithfully.", "Hans shuffles along behind you.",
  "Hans ambles after you, humming something with a great many verses.",
  "Hans catches up, puffing a little."]
hans.canFollow = function(ex)
	if refEquals(ex, trapWay) then
		printWrap strings.hansAtRim
		return false
	end if
	if ex.type != "grate" then return true
	printWrap "Hans exclaims, ""Hey- dat graten's too shmall for mein boden!"""
	return false
end function
addDaemon hans

//----------------------------------------------------------------------
// The gate guard: kills you if he sees bone.  Wear the robe (with its
// hood) and the gauntlets to get past.
//----------------------------------------------------------------------

guard = makeThing("guard", ["surly guard", "cliff"], strings.guardDesc, castleGate, Character)
guard.distractedUntil = 0   // the last turn he's looking the other way
guard.nameKnown = false     // has anyone told you he's called Cliff?
guard.sawSuit = false       // has he remarked on the suit?
// Text about him calls him Cliff; until you know that, make it "the
// guard" (two spaces before it mean it starts a sentence).
guard.named = function(s)
	if self.nameKnown then return s
	if s[:5] == "Cliff" then s = "The guard" + s[5:]
	return s.replace("  Cliff", "  The guard").replace("Cliff", "the guard")
end function
guard.addSpeech = function(topics, responses)
	if @responses isa string and responses.indexOf("Cliff") != null then
		super.addSpeech topics, function
			return guard.named(responses)
		end function
	else
		super.addSpeech topics, @responses
	end if
end function
guard.cryWolf = 0           // how often you've fooled him
guard.desc = function
	s = strings.guardDesc
	if flask.stolen then
		s += "  " + strings.guardFlaskGone
	else if flask.onPost then
		s += "  " + strings.guardFlaskPost
	else
		s += "  " + strings.guardFlaskBelt
	end if
	return s
end function
guard.distracted = function
	return state.turns <= self.distractedUntil
end function
// Whenever you chat with him, he takes a swig and sets his flask down.
guard.swig = function
	if flask.stolen or flask.onPost or self.distracted then return
	printWrap guard.named(strings.guardSwig)
	flask.onPost = true
	flask.salient = true
end function
guard.talk = function(said=null)
	if goals.alive then
		self.quiz said
		return
	end if
	printWrap strings.guardTalk
	self.swig
end function
guard.respondTo = function(topic)
	if self.quizAsking and topic[:1] != "!" then topic = "!answer " + topic
	if topic[:8] == "!answer " then
		self.answer topic[8:]
		return true
	end if
	if topic == "!alarm" then
		self.alarm
		return true
	end if
	// once you're alive, anything you say to him starts (or resumes) the quiz
	if self.wantsQuiz then
		if topic[:6] == "!quiz " then topic = topic[6:]
		self.quiz topic
		return true
	end if
	result = super.respondTo(topic)
	if result then self.swig
	return result
end function
// Shout that there's a skeleton, and he looks down the road for a turn.
guard.isAlarm = function(said)
	words = plainWords(said).split
	scary = false
	for w in ["skeleton", "skeletons", "bones", "undead", "zombie", "zombies"]
		if words.indexOf(w) != null then scary = true
	end for
	if not scary then return false
	for w in ["look", "there", "behind", "watch", "help", "quick", "run",
	  "eek", "aah", "aaah", "yikes", "coming", "over", "yonder", "road"]
		if words.indexOf(w) != null then return true
	end for
	return false
end function
guard.topicIn = function(text)
	if self.isAlarm(text) then return "!alarm"
	if self.quizAsking then return "!answer " + text
	if self.wantsQuiz then return "!quiz " + text
	return super.topicIn(text)
end function

// Cliff's quiz: once you're alive, talking to him starts it.  He has
// the Baroness's orders to open the steel door for her knight and no
// one else, so he asks three things only the knight would know.  A
// wrong answer stops it; talk to him again to go on where you left off.
guard.quizStep = 0        // the question he's on (0-2); 3 once you've passed
guard.quizAsking = false  // waiting for your answer
guard.quizStarted = false
guard.quizPassed = function
	return self.quizStep >= 3
end function
guard.quizQuestions = ["guardQ1", "guardQ2", "guardQ3"]
// Whether anything said to him should start (or resume) the quiz.
guard.wantsQuiz = function
	return goals.alive and not self.quizPassed and not self.quizAsking
end function
// Start or resume the quiz (said: what you said to him, if anything;
// if it's the answer to the question he's on, he takes it).
guard.quiz = function(said=null)
	if self.quizPassed then
		printWrap guard.named(strings.guardAfterQuiz)
		return
	end if
	if not self.quizAsking then
		if self.quizStarted then
			printWrap guard.named(strings.guardQuizResume)
			if said != null and self.isRightAnswer(self.quizStep, said) then
				self.quizAsking = true
				self.answer said
				return
			end if
		else
			printWrap guard.named(strings.guardQuizStart)
			self.quizStarted = true
		end if
	end if
	self.quizAsking = true
	printWrap strings[self.quizQuestions[self.quizStep]]
end function
// Whether said answers question n (0-2).
guard.isRightAnswer = function(n, said)
	words = " " + plainWords(said) + " "
	if n == 0 then return words.indexOf(" constance ") != null
	if n == 1 then return words.indexOf(" biscuit ") != null or words.indexOf(" biscuits ") != null
	for w in ["brooch", "broach", "sun", "pin", "jewel", "jewelry"]
		if words.indexOf(" " + w + " ") != null then return true
	end for
	return false
end function
guard.answer = function(said)
	if self.wantsQuiz then
		self.quiz said
		return
	end if
	if not self.quizAsking then
		printWrap guard.named("Cliff hasn't asked you anything.")
		return
	end if
	if not self.isRightAnswer(self.quizStep, said) then
		self.quizAsking = false
		printWrap guard.named(strings.guardQuizWrong)
		return
	end if
	self.quizStep += 1
	if not self.quizPassed then
		printWrap guard.named(strings.guardQuizRight)
		printWrap strings[self.quizQuestions[self.quizStep]]
		return
	end if
	self.quizAsking = false
	printWrap guard.named(strings.guardQuizBrooch)
	printWrap guard.named(strings.guardQuizPass)
	steelKey.moveTo Player
	scoring.awardOnce "quiz", 50, "remembering who you were"
end function
guard.alarm = function
	if self.cryWolf then printWrap guard.named(strings.guardAlarmAgain) else printWrap guard.named(strings.guardAlarm)
	self.cryWolf += 1
	self.distractedUntil = state.turns + 1
end function
guard.handleCommand = function(cmd, pass)
	words = cmd.split
	if words.indexOf("cliff") != null then self.nameKnown = true   // (you've played before)
	// a bare answer: "constance", or "a brooch, shaped like a
	// sun" (the parser can make "tell X to Y" of an answer with a comma)
	if self.quizAsking then
		if pass == 2 and not isVerb(words[0]) and not isQuoted(words[0]) then
			self.answer cmd
			return true
		end if
		parts = matchPrep("tell", "to", cmd)
		if parts and not Player.findObj(parts[0]) then
			self.answer parts.join
			return true
		end if
	end if
	// "answer constance", "reply to cliff: biscuit"
	if ["answer", "reply", "respond"].indexOf(words[0]) != null then
		rest = words[1:]
		while rest and ["to", "cliff", "guard", "him", "with", "that"].indexOf(rest[0]) != null
			rest = rest[1:]
		end while
		if not rest then
			if self.quizAsking then printWrap "What's your answer?" else printWrap guard.named("Cliff hasn't asked you anything.")
		else
			self.answer rest.join
		end if
		return true
	end if
	if ["shout", "yell", "holler", "scream", "call"].indexOf(words[0]) != null and
	  words.len > 1 and self.isAlarm(words[1:].join) then
		self.alarm
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
guard.addSpeech ["castle", "dungeon"], strings.guardCastle
guard.addSpeech ["pay", "back pay", "wages", "money", "job", "work"], strings.guardPay
guard.addSpeech ["baron", "baroness", "orders"], strings.guardBaron
guard.addSpeech ["brooch", "broach", "sun"], strings.guardBrooch
guard.addSpeech ["name"], function
	guard.nameKnown = true
	return """Cliff,"" says the guard.  ""Gate guard.  Thirty-one years, come spring."""
end function
guard.addSpeech ["skeleton", "skeletons", "bones", "bone", "undead"], strings.guardSkeletons
guard.addSpeech ["town", "tavern"], """Town's north.  Tavern's on the west side of it.  Don't tell my sergeant I told you."""
guard.addSpeech ["flask", "drink", "whisky", "belt"], function
	if flask.stolen then return guard.named("""My flask?  Had it a minute ago,"" says Cliff.  He pats his belt, and looks all around the gatepost.")
	return guard.named("""Medicinal,"" says Cliff, and winks.")
end function
guard.addSpeech ["knight", "knights", "orders", "constance", "ossian", "sir ossian"], function
	if guard.quizPassed then return guard.named(strings.guardAfterQuiz)
	return guard.named(strings.guardKnight)
end function
guard.addSpeech ["steel door", "door", "key", "steel key"], function
	if guard.quizPassed then return guard.named(strings.guardAfterQuiz)
	return guard.named(strings.guardDoor)
end function
guard.addSpeech ["wizard", "magic"], """Wizard?""  The guard spits.  ""I don't hold with magic.  Ask in the tavern."""
guard.tick = function
	if Player.location != castleGate then
		self.quizAsking = false   // (talk to him again to go on)
		// he picks his flask up again when you've gone
		if flask.onPost then
			flask.onPost = false
			flask.salient = false
		end if
		self.distractedUntil = 0
		hans.distracting = false
		return
	end if
	if self.distractedUntil and state.turns > self.distractedUntil then
		self.distractedUntil = 0
		if hans.distracting then
			hans.distracting = false
			printWrap guard.named(strings.hansDoneDistracting)
		else
			printWrap guard.named(strings.guardCalms)
		end if
	end if
	if goals.alive or (robe.worn and gauntlets.worn) then return
	if suit.worn then
		if not self.sawSuit then printWrap guard.named(strings.guardSeesSuit)
		self.sawSuit = true
		return
	end if
	if gnolan.doneWorking then
		if Player.hasSkin then printWrap strings.guardSeesSkin else printWrap strings.guardSeesFlesh
	else if not robe.worn then
		printWrap strings.guardSeesBones
	else
		printWrap strings.guardSeesHands
	end if
	die strings.guardKills
end function
addDaemon guard

// The steel key, which Cliff gives you when you pass his quiz
steelKey = makeThing("steel key", ["steel", "heavy key", "heavy steel key"], strings.steelKeyDesc, null)


for entry in [
  ["polearm", ["nasty-looking polearm", "pole", "halberd"], "guardPolearm"],
  ["armor", ["armour", "suit of armor", "buckles"], "guardArmor"]]
	item = makeThing(entry[0], entry[1], strings[entry[2] + "Desc"], guard)
	item.salient = false
	item.refusal = strings[entry[2] + "NoGet"]
end for

// Cliff's flask: on his belt, or on the gatepost after a swig.  Take
// it while he's looking the other way.  It holds the Desire.
flask = makeThing("tin flask", ["flask", "battered flask", "hip flask",
  "cliffs flask", "guards flask", "cap"], strings.flaskDesc, castleGate, Container)
flask.salient = false   // (on his belt, so his description has it)
guard.askedFor = function(wanted)
	w = plainWords(wanted)
	if not flask.stolen and (flask.isCalled(w) or ["whisky", "whiskey", "drink", "sip", "swig"].indexOf(w) != null) then
		printWrap guard.named(strings.guardFlaskMine)
		return true
	end if
	return super.askedFor(wanted)
end function
flask.onPost = false
flask.stolen = false
flask.capacity = 0
flask.descInRoom = function
	if self.onPost then return guard.named("Cliff's flask sits on the gatepost.")
	return super.descInRoom
end function
flask.desc = function
	s = strings.flaskDesc
	if self.stolen and not self.contents then s += "  It's empty."
	return s
end function
flask.listName = function
	if desire.location == self then return "a tin flask of Desire"
	return super.listName
end function
flask.canGet = function
	if self.stolen then return super.canGet
	if not self.onPost then
		printWrap guard.named("It's hooked on Cliff's belt, and he'd notice.")
		return false
	end if
	if not guard.distracted then
		printWrap guard.named(strings.guardFlaskSnatch)
		self.onPost = false
		self.salient = false
		return false
	end if
	self.stolen = true
	self.onPost = false
	self.salient = true
	self.moveTo Player
	printWrap guard.named(strings.flaskStolen)
	return false
end function
flask.contain = function(obj)
	if obj == desire then return desire.catchIn(self)
	printWrap "That won't go into the flask."
end function
flask.handleCommand = function(cmd, pass)
	if self.matches(["drink", "quaff", "sip", "taste"], cmd) then
		if self.stolen then
			printWrap guard.named("It's empty.  Cliff saw to that.")
		else
			printWrap guard.named("That's Cliff's.  He's not the sharing sort.")
		end if
		return true
	end if
	objs = matchPrep(["get", "take"], "from", cmd)
	if objs and not self.stolen and self.isCalled(objs[0]) then
		onIt = Player.location.contentNamed(objs[1])
		if onIt == guard or (onIt != null and onIt.name == "gatepost" and self.onPost) then
			state.it = self.name
			self.canGet
			return true
		end if
	end if
	if self.matches(["open", "close"], cmd) then
		printWrap "You twiddle the cap.  It's a perfectly good cap."
		return true
	end if
	objs = matchPrep("fill", "with", cmd)
	if self.matches("fill", cmd) or (objs and self.isCalled(objs[0])) then
		printWrap "There's nothing here worth putting in it."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

//----------------------------------------------------------------------
// The town: money, shops and townspeople
//----------------------------------------------------------------------

// Money is gold pieces (the original's "G.P.")
Money.name = "gold piece"
Money.singulars = ["coin", "gold piece", "piece"]
Money.altNames = ["gold", "gold pieces", "piece", "coin", "money", "cash", "gp"]

brooch.value = broochValue   // the only thing you can sell; it pays for the rest

// Make a townsperson.
makePerson = function(name, altNames, desc, location)
	return makeThing(name, altNames, desc, location, Character)
end function

// Make a thing that seller sells for price gold pieces.
makeWares = function(name, altNames, desc, seller, price)
	thing = makeThing(name, altNames, desc, seller)
	thing.price = price
	return thing
end function

// Make a piece of scenery: mentioned in the room text, so not listed,
// and not something you can pick up.
makeScenery = function(name, altNames, desc, location, noGetMsg)
	thing = makeThing(name, altNames, desc, location)
	thing.salient = false
	thing.noGetMsg = noGetMsg
	thing.canGet = function
		printWrap self.noGetMsg
		return false
	end function
	return thing
end function

// What a shopkeeper says when you can't pay
Character.cantAffordMsg = function(item)
	price = moneyPhrase(item.price)
	if item.price == 1 then price = "one gold piece"
	msg = strings.cantAfford.replace("{name}", self.fullName) + "  The price is " + price + "."
	if self.buys then
		for thing in Player.contents
			if thing isa Money or not thing.value then continue
			return msg + "  Then " + self.fullName + " notices the " + thing.name + ", and looks a good deal friendlier."
		end for
	end if
	return msg
end function

// "trade brooch for whisky": shopkeepers (with a NAMEBarter in
// strings.txt) say they deal in cash; offering a thing to anybody else is
// the same as giving it.
Character.barter = function(obj, wanted=null)
	key = self.name.lower + "Barter"
	if not strings.hasIndex(key) then
		self.contain obj
	else if obj.value then
		printWrap strings[key].replace("{thing}", obj.name)
	else
		printWrap """Cash only,"" says " + self.fullName + "."
	end if
end function

// The original's four ways of turning down something you try to sell
Character.refuseMsg = function(item)
	replies = ["""No thanks.""", self.capName + " isn't interested.",
	  self.capName + " doesn't seem to be in a buying mood.",
	  """Sorry,"" admits " + self.fullName + ", ""I'm broke."""]
	return replies[floor(rnd * replies.len)]
end function

// The tavern (7)

bartender = makePerson("bartender", ["barkeep", "barman", "barkeeper"],
  strings.bartenderDesc, tavern)
bartender.buys = true
bartender.talkMsgs = [
  """What'll it be?"" asks the bartender, polishing a mug with a rag that has seen cleaner days.",
  "The bartender leans over the bar.  ""You look like you could use a drink.  Or a sandwich.  Or several of each.""",
  """Beer's one gold piece,"" says the bartender.  ""Tab's zero gold pieces, so don't ask."""]

// What the bartender knows (ask bartender about X, or say X here)
bartender.wizardTalks = 0
bartender.addSpeech ["wizard", "wizards", "magic"], function
	bartender.wizardTalks += 1
	goals.learn "wizard"
	if bartender.wizardTalks % 2 == 1 then return strings.barWizard1
	goals.learn "gale"
	return strings.barWizard2
end function
bartender.addSpeech ["palace"], strings.barPalace
bartender.addSpeech ["wind", "gale"], strings.barWind
bartender.addSpeech ["castle"], strings.barCastle
bartender.addSpeech ["money", "gold", "cash", "coins", "work", "job"], strings.barMoney
bartender.addSpeech ["constance", "connie", "c nst ce"], strings.barConstance
bartender.addSpeech ["end of earth", "end of world", "edge of world", "edge of earth",
  "brother in law", "brotherinlaw"], strings.barEdge
bartender.addSpeech ["laundry", "washing"], strings.barLaundry
// Rumors: which way to look for the note's ingredients, but not what to
// do.  (Nothing about the elixir: the spike pit is meant to be hard.)
bartender.addSpeech ["bottle", "bottles", "jar", "jug", "cork", "corked bottle"], strings.barBottle
bartender.addSpeech ["dragon", "green dragon", "navel lint", "lint", "navel"], strings.barDragon
bartender.addSpeech ["serpent", "snake", "poison", "saliva", "poison saliva", "venom"], strings.barSerpent
bartender.addSpeech ["ice", "heart of ice", "snow", "mountain", "mountains", "peak"], strings.barIce
bartender.addSpeech ["desire", "love", "passion", "romance", "hotel", "happy hotel"], strings.barDesire
bartender.addSpeech ["elixir", "healing elixir", "healing", "medicine", "doctor"], strings.barElixir
bartender.addSpeech ["whisky", "whiskey", "flask", "liquor", "scotch"], function
	return guard.named(strings.barWhisky)
end function
bartender.addSpeech ["baron", "baroness", "daughter"], strings.barBaron
bartender.addSpeech ["guard", "cliff"], function
	guard.nameKnown = true
	return """Oh, that's Cliff,"" says the bartender.  ""He just keeps showing up for work."""
end function
bartender.addSpeech ["beer", "ale", "drink"], function
	if goals.alive and not bartender.freeBeerGiven then
		return """For you, my resurrected friend, the first one's on the house,"" says the bartender."
	end if
	return """Best beer in town,"" says the bartender.  ""Only beer in town, come to that.  One gold piece."""
end function

// Once you're alive, your first beer is free.
bartender.freeBeerGiven = false
bartender.sell = function(item)
	if refEquals(item, beer) and goals.alive and not self.freeBeerGiven then
		self.freeBeerGiven = true
		item.moveTo Player
		item.bought = true
		printWrap "The bartender slides a foaming mug across the bar, and waves away your money.  ""On the house.  It's not every day a fellow comes back from the dead."""
		return
	end if
	super.sell item
end function
// Asked for a beer when he hasn't got it (it's an old one of yours, left
// somewhere): there's plenty more where that came from.
bartender.noStock = function(objStr)
	if ["whisky", "whiskey", "scotch"].indexOf(objStr) != null then
		self.respondTo objStr
		return
	end if
	if not beer.isCalled(objStr) then
		super.noStock objStr
		return
	end if
	beer.moveTo self
	beer.bought = false
	self.sell beer
end function
bartender.addSpeech ["nilrem", "magician", "young man"], function
	if nilrem.location == tavern then return strings.barNilremHere
	return strings.barNilremGone
end function

beer = makeWares("beer", ["mug", "mug of beer", "ale", "drink"], strings.beerDesc, bartender, 1)
beer.a = "a mug of"
beer.handleCommand = function(cmd, pass)
	// your free beer, when you still have an old one: he swaps it
	objs = matchPrep(["buy", "purchase"], "from", cmd)
	if Player.has(self) and Player.location == tavern and goals.alive and
	  not bartender.freeBeerGiven and (self.matches(["buy", "purchase"], cmd) or
	  (objs and self.isCalled(objs[0]) and bartender.isCalled(objs[1]))) then
		bartender.freeBeerGiven = true
		printWrap strings.beerSwapped
		return true
	end if
	if self.matches(["drink", "quaff", "sip", "taste"], cmd) then
		if self.location != Player then
			printWrap "You'll have to buy it first."
		else
			if goals.alive then
				printWrap strings.beerDrunkAlive
			else if gnolan.doneWorking then
				printWrap strings.beerDrunkZombie
			else
				printWrap strings.beerDrunk
			end if
			// the bartender has plenty more where that came from
			self.moveTo bartender
			self.bought = false
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The shot glasses: hold them over your eyes ("cover eyes with
// glasses", or wear them) to catch the serpent's saliva (see The
// serpent).  They hold only the saliva.
glasses = makeThing("shot glasses", ["glasses", "shot glass", "glass",
  "shotglasses"], strings.glassesDesc, tavern, Container)
glasses.a = "two"
glasses.plural = true
glasses.descInRoom = function
	if saliva.location == self then return "There are two shot glasses here, full of a noxious red-black saliva."
	return strings.glassesInRoom
end function
glasses.wearable = true
glasses.contain = function(obj)
	printWrap "That won't fit in a shot glass."
end function
glasses.wear = function
	if Player.eyeCover then
		printWrap "Your eyes are already covered."
		return
	end if
	if saliva.location == self then
		printWrap "Not with saliva in them.  You'd get an eyeful."
		return
	end if
	self.worn = true
	printWrap strings.glassesWorn
end function
glasses.takeOff = function
	self.worn = false
	if saliva.location == self then
		printWrap "You lower the glasses carefully, keeping the saliva from slopping out."
	else
		printWrap "Okay, the glasses no longer cover your eyes."
	end if
end function
glasses.handleCommand = function(cmd, pass)
	if self.matches("look through", cmd) then
		state.it = self.name
		if saliva.location == self then
			printWrap "Not with saliva in them."
		else
			printWrap "You see everything you saw before, only rounder."
		end if
		return true
	end if
	objs = matchPrep("fill", "with", cmd)
	if self.matches("fill", cmd) or (objs and self.isCalled(objs[0])) then
		if saliva.location == self then
			printWrap "They're full enough, thanks."
		else if objs and pourWhisky(objs[1]) then
			// (it has said why not)
		else
			printWrap "There's nothing here worth filling them with."
		end if
		return true
	end if
	// "put glasses on eyes", "hold glasses over eyes", ...
	words = cmd.split
	if ["put", "hold", "place", "raise", "lift"].indexOf(words[0]) != null and words.indexOf("eyes") != null then
		k = 1
		while k < words.len and ["on", "over", "to", "onto", "against", "up", "in"].indexOf(words[k]) == null
			k += 1
		end while
		if not self.isCalled(words[1:k].join) then return super.handleCommand(cmd, pass)
		state.it = self.name
		Player.wearCommand "wear shot glasses"
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

makeScenery "band", ["musicians", "music", "trio", "fiddle", "lute"],
  strings.tavernBand, tavern, "The band would object.  Loudly, and off-key."
makeScenery "bar", ["counter"], "It's a long wooden bar, sticky with " +
  "decades of spilled beer.", tavern, "It's attached to the floor, and the floor is attached to the tavern."
ladies = makeScenery("ladies", ["lady", "young ladies", "audience", "girls"],
  "A pair of young ladies sit at a table, giggling over their drinks.",
  tavern, "They would scream, and the bartender is very large.")
ladies.hear = function(said)
	words = said.lower.split
	if words.indexOf("ladies") == null and words.indexOf("lady") == null and words.indexOf("girls") == null then return
	printWrap "The ladies giggle at your voice, which is understandable, as you have no vocal cords."
end function

// Nilrem, the young magician, sets off for the palace a few turns
// after you first see him in the tavern.  Along the way, he stops at
// the gale and chants the words that calm it.  He spends ten turns at
// the wizard's, then walks back to the tavern, and the next time you
// find him there he sets off again (so you can't miss the chant for
// good).  He'd go fission with the wizard, but if you've never heard
// the chant by then (you can cross the gale by lugging a rock), he
// stays, and keeps making his trips until you have.
nilrem = makePerson("Nilrem", ["nilrem", "magician", "young man", "man",
  "show-off"], strings.nilremDescTavern, tavern)
nilrem.a = ""
nilrem.timer = 0   // turns into his trip (0: in the tavern, waiting for you)
nilrem.heard = {}  // which lines of the chant you've heard (by turn of his trip)
nilrem.chantHeard = false   // the whole chant, from him, the wizard, or yourself
nilrem.desc = function
	if self.location == tavern then return strings.nilremDescTavern
	if self.location == wizardsShack then return strings.nilremDescShack
	return strings.nilremDescWalking
end function
nilrem.descInRoom = function
	if not self.seen then
		self.seen = true
		return self.desc
	end if
	if self.location == tavern then return "The young magician is still showing off for the ladies."
	return "Nilrem is here."
end function
nilrem.talk = function(said=null)
	if self.location == tavern then
		printWrap strings.nilremTalkTavern
	else if self.location == wizardsShack and wizard.location == null then
		printWrap strings.nilremTalkAlone
	else if self.location == wizardsShack then
		printWrap "Nilrem puts a finger to his lips.  ""Shh!  The wizard's thinking."""
	else if self.timer > self.homeward then
		printWrap strings.nilremTalkReturning
	else
		printWrap strings.nilremTalkWalking
	end if
end function

// What he'll tell you, in the tavern or on the road; anything else gets
// the same brush-off as TALK TO NILREM.
nilrem.dontKnow = function(topic)
	self.talk
end function
nilrem.tells = function(key, goal)
	if self.location == wizardsShack then
		self.talk
		return ""
	end if
	if goal then goals.learn goal
	return strings[key]
end function
nilrem.addSpeech ["palace"], function
	return nilrem.tells("nilremPalace", "wizard")
end function
nilrem.addSpeech ["wizard", "job", "apprentice"], function
	return nilrem.tells("nilremWizard", "wizard")
end function
nilrem.addSpeech ["wind", "gale", "hot air"], function
	return nilrem.tells("nilremWind", null)
end function
nilrem.addSpeech ["magic", "magic words", "words", "spell", "spells", "chant", "trick", "tricks"], function
	return nilrem.tells("nilremMagic", null)
end function

// His walk, one step per turn: [turn, room to go to, what you see if
// you're where he leaves, what you see if you're where he arrives].
nilrem.route = [
  [5, southEnd, "The young magician (Nilrem, one of the ladies calls him) gets up and saunters out of the tavern.  ""Off to the palace, to see the wizard again,"" sighs one of the ladies."],
  [6, inTown, "Nilrem saunters off to the north."],
  [7, grasslandsNearTown, "Nilrem is heading towards the palace to the west."],
  [8, grasslandsBreeze, "Nilrem continues to head west."],
  [9, grasslandsWind, "Nilrem continues to head west."],
  [10, grasslandsNearPalace, "Nilrem continues to head west."],
  [14, wizardsShack, "Nilrem disappears into the palace.",
    "Nilrem strolls in, looking pleased with himself."],
  // ten turns later, back to the tavern
  [24, grasslandsNearPalace, "Nilrem stretches, says, ""Well, the ladies won't impress themselves,"" and heads out the door.",
    "Nilrem comes out of the palace and lets the wind blow him east, toward town."],
  [25, grasslandsWind, "Nilrem lets the wind carry him east.",
    "Nilrem comes along from the west, heading for town."],
  [26, grasslandsBreeze, "Nilrem strolls off east, toward town.",
    "Nilrem comes along from the west, heading for town."],
  [27, grasslandsNearTown, "Nilrem strolls off east, toward town.",
    "Nilrem comes along from the west, heading for town."],
  [28, inTown, "Nilrem heads east, into town.",
    "Nilrem comes in from the grasslands and heads south."],
  [29, southEnd, "Nilrem saunters off to the south.",
    "Nilrem saunters in from the north."],
  [30, tavern, "Nilrem goes into the tavern.",
    "Nilrem strolls in and makes straight for the ladies' table."]]
nilrem.homeward = 23   // after this turn of his trip, he's heading home
nilrem.tripLength = 30 // back in the tavern
nilrem.chants = {
  11: "Nilrem pauses, as if thinking.",
  12: "He begins to chant: ""Frippin on the jim jam.""",
  13: """Footen on the wazza."""}

nilrem.tick = function
	if self.location == null then return
	// once the wizard's gone, and you know the chant, Nilrem goes too, as
	// soon as you're not looking
	if self.chantHeard and wizard.location == null and self.location != Player.location then
		self.moveTo null
		return
	end if
	if self.timer == 0 then
		if Player.location != tavern or self.location != tavern then return
	end if
	self.timer += 1
	for step in self.route
		if step[0] != self.timer then continue
		arriveMsg = "Nilrem wanders onto the scene."
		if step.len > 3 then arriveMsg = step[3]
		if self.timer == 5 and Player.location == tavern then goals.learn "wizard"   // (the lady says so)
		self.walkTo step[1], step[2], arriveMsg
	end for
	if self.chants.hasIndex(self.timer) and Player.location == self.location then
		printWrap self.chants[self.timer]
		self.heard[self.timer] = true
		if self.heard.hasIndex(12) and self.heard.hasIndex(13) then self.chantHeard = true
	end if
	if self.timer >= self.tripLength then self.timer = 0
end function
addDaemon nilrem

//----------------------------------------------------------------------
// The wizard (22): absent-minded, with a demon on his beard.  He lays
// out the plan one step at a time: a brain first, then Gnolan for
// flesh, then skin.
//----------------------------------------------------------------------

wizard = makePerson("wizard", ["old man", "mage", "sorcerer"],
  strings.wizardDesc, wizardsShack)
wizard.buys = true
wizard.noticed = false    // has he noticed you yet?
wizard.brainDone = false  // has he given you your new brain?
wizard.planStep = 0       // which part of the plan he tells you next

// What he tells you to do next.
wizard.plan = function
	if self.returned then return self.planTopic(strings.wizardPlanForgot)
	if not self.brainDone then
		goals.learn "brain"
		return strings.wizardPlanBrain
	end if
	steps = [strings.wizardPlanGnolan, strings.wizardPlanSkin]
	i = self.planStep % steps.len
	goals.learn ["gnolan", "skin"][i]
	self.planStep += 1
	return steps[i]
end function

wizard.talk = function(said=null)
	if said != null then
		words = plainWords(said).split
		if words.indexOf("hello") != null or words.indexOf("hi") != null then
			printWrap "The wizard replies, ""Yes, isn't it?"""
			if self.noticed then return
		end if
	end if
	if self.returned then
		if goals.alive then printWrap strings.wizardAfter else printWrap strings.wizardForgot
		return
	end if
	if not self.noticed then
		self.noticed = true
		printWrap strings.wizardNotices
	end if
	printWrap self.plan
end function

wizard.contain = function(obj)
	if not refEquals(obj, brain) then
		printWrap "The wizard peers at the " + obj.name + ", murmurs ""Fascinating,"" and hands it back."
		return
	end if
	obj.moveTo null
	self.brainDone = true
	self.noticed = true
	self.planStep = 0
	printWrap strings.wizardTakesBrain
	printWrap strings.wizardAfterBrain
	printWrap self.plan
	scoring.awardOnce "brain", 12, "getting a new brain"
end function

wizard.addSpeech ["brain", "brains"], function
	if not wizard.brainDone then
		goals.learn "brain"
		return strings.wizardPlanBrain
	end if
	return """How's the new brain?"" asks the wizard.  ""They take a little breaking in.  Don't think anything too heavy for a week or so."""
end function
wizard.addSpeech ["gnolan", "gnome", "gnomes", "flesh", "cave", "caves",
  "hills", "mountain", "guards", "gadget", "gadgets"], function
	if not wizard.brainDone then return strings.wizardNotYet
	goals.learn "gnolan"
	return strings.wizardPlanGnolan
end function
wizard.addSpeech ["skin"], function
	if not wizard.brainDone then return strings.wizardNotYet
	goals.learn "skin"
	return strings.wizardPlanSkin
end function
wizard.addSpeech ["body", "help", "plan", "resurrection", "alive", "life",
  "skeleton", "bones"], function
	return wizard.plan
end function
wizard.addSpeech ["ingredients"], function
	if wizard.returned then return wizard.planTopic(strings.wizardNoteTopic)
	return """I wouldn't touch the ingredients,"" says the wizard.  ""I've forgotten what most of them are ingredients of."""   // (those on the shelf)
end function
wizard.addSpeech ["note", "list", "recipe"], function
	if wizard.returned then return wizard.planTopic(strings.wizardNoteTopic)
	return strings.wizardNoteTopic
end function
wizard.addSpeech ["fission", "fishing", "trip", "rod", "isotope", "isotope rod",
  "uranium"], function
	if wizard.returned then return strings.wizardFission
	return """Fission?"" says the wizard.  ""Love to.  Never have the time."""
end function
wizard.addSpeech ["demon", "creature", "beard"],
  """What demon?"" asks the wizard, batting absently at the creature gnawing on his beard."
wizard.addSpeech ["palace", "shack"], strings.wizardPalace
wizard.addSpeech ["nilrem", "boy", "apprentice"],
  """Nilrem?  Promising boy,"" says the wizard.  ""Talks too much.  Comes out here to sweep up, and has never once swept."""
wizard.addSpeech ["wind", "gale", "chant", "words", "magic words"], function
	nilrem.chantHeard = true
	return strings.wizardWind
end function
wizard.addSpeech ["ball", "light", "ball of light", "fred"],
  """Oh, that's Fred,"" says the wizard.  ""He's shy."""

demon = makeScenery("demon", ["little demon", "creature", "gruesome demon"],
  strings.demonDesc, wizardsShack, "The demon hisses at you and clamps down harder on the beard.  The wizard doesn't seem to notice.")
demon.contain = function(obj)
	printWrap "The demon looks at the " + obj.name + ", looks at the beard, and stays with the beard."
end function
fred = makeScenery("ball of light", ["ball", "light", "glowing ball", "fred"],
  "All you can see of it is a faint glow from behind a bookcase.", wizardsShack,
  "Every time you reach for it, it scoots farther behind the bookcase.")
fred.contain = function(obj)
	printWrap "You hold out the " + obj.name + ".  The ball of light dims politely, and scoots farther behind the bookcase."
end function
fred.handleCommand = function(cmd, pass)
	if self.matches(["talk to", "talk with", "speak to", "speak with", "chat with"], cmd) then
		printWrap strings.fredTalk
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
ingredients = makeScenery("ingredients", ["ingredient", "powders", "powder", "heaps", "heap", "roots", "saucers"],
  strings.wizardIngredients, wizardsShack, """Ah-ah,"" says the wizard, without looking.  ""Not those.""")
books = makeScenery("books", ["book", "ancient books"],
  "Ancient books bound in leather, and in a few cases in something you'd rather not think about.  The titles are in no language you know.",
  wizardsShack, """Ah-ah,"" says the wizard, without looking.  ""Not those.""")
bookcase = makeScenery("bookcase", ["bookcases", "bookshelf", "bookshelves", "shelf", "shelves"],
  strings.bookcaseDesc, wizardsShack, "It's full of books, and very heavy, and the wizard is watching.")
bookcase.lookBehind = function
	printWrap strings.fredGlimpse
end function
bookcase.handleCommand = function(cmd, pass)
	if self.matches(["move", "push", "pull", "slide", "shift"], cmd) then
		printWrap self.noGetMsg + "  Behind it, something small and bright holds very still."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The knight's token: the Baroness paid the wizard with it for her sleep
// spell, and he uses it as a bookend.  Not listed; you spot it by
// examining the bookcase.
statuette = makeScenery("statuette", ["bronze statuette", "horse", "warhorse",
  "bookend", "bronze horse", "figurine", "token"], "", wizardsShack,
  """Ah-ah,"" says the wizard, without looking.  ""That's my bookend.""")
statuette.desc = function
	if goals.alive then return strings.statuetteDesc + "  " + strings.statuetteRecall + "  " + strings.statuetteAlive
	if wizard.brainDone then return strings.statuetteDesc + "  " + strings.statuetteRecall
	return strings.statuetteDesc + "  " + strings.statuetteNoRecall
end function
wizard.addSpeech ["statuette", "bookend", "horse", "token"],
  """My bookend?  Lovely, isn't it?"" says the wizard.  ""Somebody gave it to me.  Or I gave it to somebody.  One of those."""

// Ron Company (9)

ron = makePerson("Ron", ["ron", "salesman", "clerk"], strings.ronDesc, ronCompany)
ron.a = ""
ron.talkMsgs = [
  """Have you seen the Veg-O-Matic?"" asks Ron.  ""It slices!  It dices!  Only fifteen gold pieces!""",
  """But wait, there's more!"" says Ron, then seems to forget what more there was.",
  "Ron grins wider, which you wouldn't have thought possible.  ""Operators are standing by!""  You see no operators."]

ron.addSpeech ["veg-o-matic", "vegomatic", "gadget", "contraption", "merchandise", "price", "cost", "money"], function
	if vegOMatic.bought then return strings.ronSoldOut
	return strings.ronGadgetTalk
end function
ron.sell = function(item)
	super.sell item
	if vegOMatic.bought then self.talkMsgs[0] = """How's the Veg-O-Matic?"" asks Ron.  ""Still slicing?  Still dicing?"""
end function
ron.addSpeech ["sign", "19 95", "1995", "shelf", "shelves"], strings.ronSignTalk

// It's not his flame, but he knows whose it is
ron.flameMsg = function(obj)
	if not refEquals(obj, flame) then return false
	printWrap strings.ronNotMyFlame
	return true
end function
ron.buy = function(item)
	if not self.flameMsg(item) then super.buy item
end function
ron.contain = function(obj)
	if not self.flameMsg(obj) then super.contain obj
end function
ron.barter = function(obj, wanted=null)
	if not self.flameMsg(obj) then super.barter obj, wanted
end function
ron.addSpeech ["refund", "money back", "guarantee", "flame"], function
	if Player.has(flame) then return strings.ronNotMyFlame
	return strings.ronNoRefund
end function

vegOMatic = makeWares("Veg-O-Matic", ["veg-o-matic", "vegomatic", "veg",
  "gadget", "contraption", "device"], strings.vegOMaticDesc, ron, 15)
vegOMatic.size = 2

makeScenery "shelves", ["shelf", "gadgets", "contraptions", "merchandise",
  "sign", "signs", "potato", "peeler"], strings.ronGadgets, ronCompany,
  """Ah ah ah,"" says Ron, wagging a finger.  ""Those are display models."""

// The umbrella shop (11)

ian = makePerson("Ian", ["ian", "salesman", "umbrella salesman"],
  strings.ianDesc, umbrellaShop)
ian.a = ""
ian.buys = true
ian.talkMsgs = [
  """Lovely weather for an umbrella,"" says Ian.  It's sunny out.",
  """Umbrellas keep off the rain, the sun, and the wind,"" Ian says.  ""Well, two out of three.""",
  "Ian straightens a rack of umbrellas that didn't need straightening."]
ian.saleMsg = function(item)
	return strings.ianGivesUmbrella
end function
ian.noStock = function(objStr)
	if objStr.indexOf("umbrella") != null and umbrella.bought then
		printWrap strings.ianOneOnly
	else if objStr.indexOf("umbrella") != null and umbrella.location == self then
		self.sell umbrella   // ("buy red umbrella": he picks the color)
	else
		super.noStock objStr
	end if
end function

ian.addSpeech ["palace", "wizard"], strings.ianPalace
ian.addSpeech ["wind", "gale", "weather", "rain"], strings.ianWind
ian.addSpeech ["umbrella", "price", "cost", "money", "merchandise"], strings.ianUmbrellas

umbrella = makeWares("umbrella", ["brolly", "parasol"], strings.umbrellaDesc, ian, 0)
umbrella.size = 2
umbrella.isOpen = false
umbrella.fullName = function
	if self.isOpen then return "an open umbrella"
	return "an umbrella"
end function
// Pointing it about, or holding it up as a shield: one reply for all
umbrella.isWaving = function(cmd)
	words = cmd.split
	if ["point", "aim", "tilt", "angle", "hold", "use"].indexOf(words[0]) == null then return false
	for i in range(words.len, 2)
		if not self.isCalled(words[1:i].join) then continue
		rest = words[i:]
		if words[0] == "use" then return rest and rest[0] == "as"
		return true
	end for
	return false
end function
umbrella.handleCommand = function(cmd, pass)
	if self.location == Player and self.isWaving(cmd) then
		state.it = self.name
		printWrap "You try the umbrella this way and that.  It makes you feel rather dashing, and makes no other difference."
		return true
	end if
	for verb in ["open", "close", "shut"]
		if not self.matches(verb, cmd) then continue
		if self.location != Player then
			printWrap "You aren't holding the umbrella."
		else if self.isOpen == (verb == "open") then
			printWrap "It's already " + "closed open".split[verb == "open"] + "."
		else if verb == "open" then
			self.isOpen = true
			printWrap strings.umbrellaOpened
			if Player.location == grasslandsWind then printWrap "The wind gives it an experimental tug."
			if Player.location == grasslandsNearPalace then
				print
				umbrellaFlight
			end if
		else
			self.isOpen = false
			printWrap "Okay, the umbrella is now closed."
		end if
		return true
	end for
	return super.handleCommand(cmd, pass)
end function

umbrellaNames = ["rack", "umbrellas"]
for hue in ["blue", "red", "green", "clear", "clearly blue"]
	umbrellaNames.push hue + " umbrella"
	umbrellaNames.push hue + " umbrellas"
end for
racks = makeScenery("racks", umbrellaNames, "Racks and racks of " +
  "umbrellas: blue, red, green, clear, and clearly blue.", umbrellaShop,
  "")
racks.canGet = function   // (they're free: he picks the color)
	if umbrella.location == ian then ian.sell umbrella else printWrap strings.ianOneOnly
	return false
end function

// The -R-Us store (12).  Each time you leave, it changes its name and
// what it sells: Charmz, then Brainz, Skinz and Flamze, and round again.
proprietor = makePerson("proprietor", ["owner", "shopkeeper", "storekeeper"],
  strings.proprietorDesc, rusShop)
proprietor.buys = true
proprietor.talkMsgs = [
  """Everything you see is backed by our Satisfaction Guarantee!"" says the proprietor, washing his hands in the air.",
  """Don't see what you want?"" the proprietor asks.  ""Step outside and come back in!  We restock constantly!""",
  "The proprietor smiles his etched-on smile.  ""A discerning customer!  I can always tell."""]
proprietor.noStock = function(objStr)
	// "buy charms": one will have to do
	item = rusShop.stock[rusShop.current]
	if objStr == rusShop.plurals[rusShop.current] and item.location == self then
		self.sell item
		return
	end if
	// "buy 560 degree flame"
	lastWord = objStr.split[-1]
	if item.location == self and (item.isCalled(lastWord) or lastWord == rusShop.plurals[rusShop.current]) then
		if refEquals(item, flame) then printWrap strings.proprietorHowHot else self.sell item
		return
	end if
	for item in rusShop.stock
		if item.isCalled(objStr) and item.bought then
			printWrap strings.proprietorSoldOut
			return
		end if
	end for
	printWrap strings.proprietorRestock
end function

// The Satisfaction Guarantee: he takes back the flame (which is no good
// for the wizard's note), so that buying it can't leave you short.  Sell,
// give, return or trade it to him, or ask for a refund.
proprietor.refund = function
	if not Player.has(flame) then
		printWrap strings.proprietorNoRefund
		return
	end if
	flame.bought = false
	flame.moveTo null
	if rusShop.stock[rusShop.current] == flame then flame.moveTo self
	Player.receive flame.price
	printWrap strings.proprietorRefund.replace("{price}", moneyPhrase(flame.price))
end function
proprietor.buy = function(item)
	if refEquals(item, flame) then self.refund else super.buy item
end function
proprietor.contain = function(obj)
	if refEquals(obj, flame) then self.refund else super.contain obj
end function
proprietor.barter = function(obj, wanted=null)
	if refEquals(obj, flame) then self.refund else super.barter obj, wanted
end function
proprietor.handleCommand = function(cmd, pass)
	words = cmd.split
	if ["return", "refund"].indexOf(words[0]) != null then
		what = words[1:].join.replace(" to proprietor", "")
		if not what or flame.isCalled(what) then
			self.refund
			return true
		end if
	end if
	return super.handleCommand(cmd, pass)
end function
proprietor.addSpeech ["refund", "money back", "guarantee", "satisfaction", "satisfaction guarantee"], function
	proprietor.refund
	return ""
end function

charm = makeWares("charm", ["good luck charm", "token", "lucky charm"],
  strings.charmDesc, proprietor, 10)
brain = makeWares("brain", ["gray matter", "grey matter", "grapefruit"],
  strings.brainDesc, null, 19)
skin = makeWares("skin", ["tan skin"], strings.skinDesc, null, 9)
skin.size = 2
flame = makeWares("flame", ["fire"], strings.flameDesc, null, 7)
// It can't be made any hotter, however you go about it: one reply for all
hotPlaces = ["fire", "small fire", "fireplace", "stone fireplace", "hearth", "bonfire", "flames",
  "fissure", "steaming fissure", "crack", "steam", "magma", "lava", "molten rock", "crater", "volcano", "ember", "sun"]
flame.handleCommand = function(cmd, pass)
	heating = self.matches(["heat", "heat up", "warm", "warm up", "turn up", "feed", "fan", "stoke"], cmd) or cmd == "turn flame up"
	for verb in ["heat", "warm"]
		for prep in ["with", "in", "over", "on"]
			objs = matchPrep(verb, prep, cmd)
			if objs and self.isCalled(objs[0]) then heating = true
		end for
	end for
	for prep in ["in", "into", "inside", "on", "over", "to", "with"]
		objs = matchPrep(["put", "hold", "stick", "dip", "touch", "add", "drop", "throw", "light"], prep, cmd)
		if objs and self.isCalled(objs[0]) and hotPlaces.indexOf(objs[1]) != null and Player.findObj(objs[1]) != null then heating = true
	end for
	if not heating then return super.handleCommand(cmd, pass)
	state.it = self.name
	printWrap strings.flameNoHotter
	return true
end function
flame.contain = function(obj)
	if refEquals(obj, self) then
		printWrap strings.flameNoHotter
	else
		printWrap "It would be a waste of a perfectly good " + obj.name + "."
	end if
end function

rusShop.stock = [charm, brain, skin, flame]
rusShop.names = ["Charmz-R-Us", "Brainz-R-Us", "Skinz-R-Us", "Flamze-R-Us"]
rusShop.plurals = ["charms", "brains", "skins", "flames"]
rusShop.current = 0          // index into the lists above
rusShop.playerInside = false

rusShop.rotate = function
	old = self.stock[self.current]
	if old.location == proprietor then old.moveTo null
	self.current = (self.current + 1) % self.stock.len
	self.name = self.names[self.current]
	next = self.stock[self.current]
	if not next.bought then next.moveTo proprietor
end function

rusShop.tick = function
	if self.playerInside and Player.location != self then self.rotate
	self.playerInside = (Player.location == self)
end function
addDaemon rusShop

proprietor.addSpeech ["merchandise", "stock", "goods", "wares", "shelves"], function
	item = rusShop.stock[rusShop.current]
	if item.location != proprietor then return strings.proprietorSoldOut
	return proprietor.pitch(item)
end function
proprietor.addSpeech ["price", "cost", "money"], function
	item = rusShop.stock[rusShop.current]
	if item.location != proprietor then return strings.proprietorSoldOut
	return strings.proprietorPrice.replace("{item}", item.name).replace("{price}", moneyPhrase(item.price))
end function
proprietor.addSpeech ["name", "store", "shop"], strings.proprietorRestock
// his wares: his patter and the price, if it's what he has now
proprietor.pitch = function(item)
	return strings["proprietorPitch" + item.name[0].upper + item.name[1:]].replace("{price}", moneyPhrase(item.price))
end function
proprietorWares = function(item)
	proprietor.addSpeech [item.name], function
		if item.location == proprietor then
			return proprietor.pitch(item)
		end if
		if refEquals(item, flame) and Player.has(flame) then return strings.proprietorFlameTrouble
		if item.bought then return strings.proprietorSoldOut
		return strings.proprietorRestock
	end function
end function
for item in rusShop.stock
	proprietorWares item
end for
proprietor.addSpeech ["degree", "temperature", "heat", "hot", "560"], function
	if flame.location == proprietor then return strings.proprietorHowHot
	return strings.proprietorRestock
end function

shelves = makeThing("shelves", ["shelf", "sign", "stock"], "", rusShop)
shelves.a = "the"
shelves.isCalled = function(s)
	return super.isCalled(s) or s == rusShop.plurals[rusShop.current]
end function
shelves.fixed = true   // listed (so you see the stock), but not for "get all"
shelves.desc = function
	return strings.rusShelves.replace("{stock}", rusShop.plurals[rusShop.current])
end function
shelves.descInRoom = function
	return self.desc
end function
shelves.canGet = function
	printWrap "The proprietor coughs politely.  ""If you'd care to BUY something, sir?"""
	return false
end function

// Uptown (13): the evangelist

evangelist = makePerson("evangelist", ["preacher", "prophet", "man",
  "bearded man", "crate"], strings.evangelistDesc, uptown)
evangelist.introDesc = strings.evangelistDesc
evangelist.accosted = false
evangelist.gifts = 0
evangelist.turnsHere = 0
evangelist.shouts = [
  """FIFTY THOUSAND coins!"" the evangelist reminds the street.  ""By WINTER!""",
  """Zeus is WATCHING!"" cries the evangelist.  ""Mostly ME, but STILL!""",
  """Repent!"" shouts the evangelist.  ""Or at least DONATE!"""]
evangelist.talkMsgs = [
  """Talk is cheap, Brother!"" cries the evangelist.  ""Coins are not!""",
  """Zeus SPOKE to me!"" the evangelist tells you.  ""He has a VERY loud voice!"""]

evangelist.tick = function
	if Player.location != uptown then
		self.turnsHere = 0
		return
	end if
	if not self.accosted then
		self.accosted = true
		printWrap strings.evangelistAccosts
		return
	end if
	self.turnsHere += 1
	if self.turnsHere % 4 == 0 then printWrap self.shouts[floor(rnd * self.shouts.len)]
end function
addDaemon evangelist

evangelist.addSpeech ["zeus", "god", "gods", "winter"], strings.evangelistZeus
evangelist.addSpeech ["pray", "prayer", "praying", "advice", "help"], strings.evangelistPrayer
evangelist.addSpeech ["resurrection", "dead", "death", "alive", "life"], strings.evangelistResurrection
evangelist.addSpeech ["money", "coin", "gold", "fifty thousand"], strings.evangelistMoney

// Given money, he whispers a hint (two of them, then just thanks).
evangelist.contain = function(obj)
	if not (obj isa Money) then return super.contain(obj)
	obj.moveTo null
	self.gifts += 1
	if self.gifts == 1 then
		printWrap strings.evangelistHint1
	else if self.gifts == 2 then
		printWrap strings.evangelistHint2
	else
		printWrap strings.evangelistHint3
	end if
end function

// "give gold to evangelist", with no amount, would hand him the lot
evangelist.handleCommand = function(cmd, pass)
	for verb in ["give", "pay", "donate"]
		objs = matchPrep(verb, "to", cmd)
		if objs and self.isCalled(objs[1]) and leadingCount(objs[0]) == null then
			obj = Player.findObj(objs[0], true)
			if obj isa Money and obj.count > 1 then
				printWrap strings.evangelistHowMuch
				return true
			end if
		end if
	end for
	if self.matches(["pay", "donate to", "tip"], cmd) then
		printWrap strings.evangelistHowMuch
		return true
	end if
	objs = matchPrep(["pay", "donate"], "to", cmd)
	if objs and self.isCalled(objs[1]) then return Player.handleCommand("give " + objs[0] + " to " + objs[1], pass)
	return super.handleCommand(cmd, pass)
end function

// McSlop (14): Buff

buff = makePerson("Buff", ["buff", "girl", "counter girl", "teenager"], strings.buffDesc, mcSlop)
buff.a = ""
buff.talkMsgs = [
  """Hi!  Welcome to McSlop!"" says Buff brightly.  ""Can I take your order?""",
  """Would you like fries with that?"" Buff asks.  You haven't ordered anything.",
  strings.buffShortStaffed]
buff.addSpeech ["food", "menu", "burger", "mcslop burger", "double mcslop", "slop o fish",
  "slopofish", "fish", "fries", "shake", "mystery shake", "sandwich", "order", "special"], strings.buffFood
buff.addSpeech ["price", "prices", "tape", "masking tape", "cost", "money"], strings.buffPrices
buff.addSpeech ["manager", "boss", "staff", "staffing", "staffed", "short staffed",
  "shortstaffed", "understaffed", "short handed", "shorthanded", "employees", "workers",
  "coworkers", "busy", "grill", "fryer"], strings.buffManager

// Ask her about a job, or offer to help, and you can play the cooking
// mini-game for money.
buff.shifts = 0   // how many you've worked
buff.offerJob = function
	if self.shifts then printWrap strings.buffJobAgain else printWrap strings.buffJob
	print
	answer = ui.askYesNo("Play the cooking minigame [Y/N]?")
	if answer == null then return
	if not answer then
		printWrap strings.buffJobNo
		return
	end if
	pay = ui.playCooking
	if pay == null then
		printAside "[Sorry: the cooking minigame runs only in Mini Micro.]"
		return
	end if
	self.shifts += 1
	if pay > 0 then
		Player.receive pay
		printWrap strings.buffPaid.replace("{money}", moneyPhrase(pay))
	else
		printWrap strings.buffUnpaid
	end if
end function
buff.addSpeech ["job", "work", "working", "hire", "hiring", "employment", "shift", "help",
  "help wanted", "helping", "cook", "cooking", "volunteer", "apply", "minigame", "mini game"], function
	buff.offerJob
end function

// Whether cmd offers her help or asks for work: OFFER TO HELP, HELP BUFF,
// GIVE BUFF A HAND, APPLY FOR JOB, COOK, PLAY MINIGAME...
buff.offeredHelp = function(cmd)
	words = cmd.split
	verb = words[0]
	rest = words[1:]
	for c in Player.charactersHere
		if not refEquals(c, self) and c.namedIn(rest.join) then return false
	end for
	hasAny = function(list)
		for w in list
			if rest.indexOf(w) != null then return true
		end for
		return false
	end function
	if ["cook", "work", "volunteer", "apply", "assist"].indexOf(verb) != null then return true
	if verb == "help" then   // (HELP alone lists commands)
		return self.isCalled(rest.join) or hasAny(["out", "her", "cook", "work", "with", "in", "here"])
	end if
	if verb == "offer" or verb == "give" then
		return hasAny(["help", "work", "cook", "assist", "assistance", "services", "hand"])
	end if
	if verb == "get" or verb == "take" then return hasAny(["job", "work", "shift"])
	if verb == "play" then return hasAny(["minigame", "game", "mini-game"])
	if verb == "ask" and rest and ["to", "if", "whether"].indexOf(rest[0]) != null then
		return hasAny(["help", "work", "cook", "job"])
	end if
	return false
end function
buff.handleCommand = function(cmd, pass)
	if self.offeredHelp(cmd) then
		state.it = self.name
		self.offerJob
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
buff.noStock = function(objStr)
	if goals.alive then
		printWrap strings.buffNoFoodAlive
	else if Player.hasSkin then
		printWrap strings.buffNoFoodSkin
	else if gnolan.doneWorking then
		printWrap strings.buffNoFoodFlesh
	else
		printWrap strings.buffNoFood
	end if
end function

makeScenery "menu", ["menu board", "board", "prices"], strings.mcSlopMenu,
  mcSlop, "It's nailed to the wall, high up, out of reach of disgruntled customers."
makeScenery "tables", ["table", "chairs", "chair", "cups", "cup", "paper cups",
  "paper cup", "napkins", "napkin", "boxes", "box"], strings.mcSlopTables, mcSlop,
  "Leave it for the busboy.  There isn't one, but leave it anyway."
makeScenery "counter", [], "A long plastic counter, wiped to a " +
  "shine that it has clearly never had.", mcSlop,
  "It's bolted down, like everything else that matters here."

//----------------------------------------------------------------------
// Exits
//----------------------------------------------------------------------

makeDoor dungeon, "north", guardRoom, "heavy wooden door", ["door", "wooden door"],
  "It's a heavy wooden door, with iron bands and a stout lock.", skeletonKey

makeDoor guardRoom, "west", bathroom, "door", ["door"],
  "An average-looking door marked ""comfort station."""

// its lock, seen from either side
makeLock = function(room, dir)
	lock = makeScenery("lock", ["keyhole", "stout lock", "door lock"], "", room, "It's part of the door.")
	lock.dir = dir
	lock.door = function
		return exitOf(self.location, self.dir)
	end function
	lock.desc = function
		if self.door.locked then return "It's a stout iron lock, with a keyhole in it.  It's locked."
		return "It's a stout iron lock, with a keyhole in it.  It isn't locked."
	end function
	lock.useWith = function(tool)
		self.door.useKey "unlock", tool
		return true
	end function
	lock.contain = function(obj)
		self.door.useKey "unlock", obj
	end function
	lock.handleCommand = function(cmd, pass)
		for verb in ["unlock", "open", "lock"]
			if self.matches(verb, cmd) then return self.door.handleCommand(verb + " " + self.dir, 1)
			objs = matchPrep(verb, "with", cmd)
			if objs and self.isCalled(objs[0]) then return self.door.handleCommand(verb + " " + self.dir + " with " + objs[1], 1)
		end for
		return super.handleCommand(cmd, pass)
	end function
end function
makeLock dungeon, "north"
makeLock guardRoom, "south"

// the grate is too small for Hans, but just right for a skeleton
grates = Exit.connect(dungeon, "west", westOfCastle, "east")
for g in grates
	g.type = "grate"
	g.altNames = ["grate"]
	g.desc = strings.westGrateDesc
	g.successMsg = function
		if gnolan.doneWorking then return "You squeeze through the grate.  It was roomier when you were all bones."
		return "You squeeze your bony frame through the grate."
	end function
end for

// The bathroom mirror shows what you are now.
mirror = makeScenery("mirror", ["cracked mirror", "reflection"],
  "", bathroom, "It's screwed to the wall, and seven more years of bad luck is the last thing you need.")
mirror.desc = function
	if guard.quizPassed then return strings.mirrorOssian
	if goals.alive then return strings.mirrorAlive
	if Player.hasSkin then return strings.mirrorSkin
	if gnolan.doneWorking then return strings.mirrorZombie
	return strings.mirrorBones
end function
mirror.showsPlayer = true
mirror.handleCommand = function(cmd, pass)
	// ("look at myself in the mirror" is the same as "look in mirror")
	for me in [" me", " myself", " self", " yourself"]
		cmd = cmd.replace(me + " in ", " in ").replace("look at in ", "look in ").replace("examine in ", "look in ")
	end for
	if self.matches(["look in", "look into", "check"], cmd) then
		self.describe
		return true
	end if
	if self.matches(["break", "smash", "shatter", "hit", "kick", "punch"], cmd) then
		if Player.location == hotelRoom then
			printWrap "It's on the ceiling, and you'd be under it."
		else
			printWrap "Somebody already has, by the look of it, and see how the place turned out."
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// the bathroom window is missing, so you can climb out (but not back in)
bathroomWindow = new Exit
bathroomWindow.name = "west"
bathroomWindow.type = "window"
bathroomWindow.altNames = ["window"]
bathroomWindow.desc = "The window is missing.  Not broken; missing."
bathroomWindow.dest = westOfCastle
bathroomWindow.successMsg = "You climb out through the empty window frame and drop to the ground."
bathroomWindow.descInRoom = "The window to the west is missing entirely."
bathroomWindow.moveTo bathroom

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

// The inner castle (new), for the ending; see "The end of the game"
addExits courtyard, {"s":castleHall}
addExits castleHall, {"n":courtyard, "e":mechRoom}
addExits mechRoom, {"w":castleHall}

// Town
addExits tavern, {"e":southEnd}
addExits southEnd, {"n":inTown, "e":ronCompany, "s":castleGate, "w":tavern, "sw":westOfCastle}
addExits ronCompany, {"w":southEnd}
addExits inTown, {"n":uptown, "e":umbrellaShop, "s":southEnd, "w":grasslandsNearTown}
addExits umbrellaShop, {"w":inTown}
addExits rusShop, {"e":uptown}
addExits uptown, {"n":northEnd, "e":mcSlop, "s":inTown, "w":rusShop}
addExits mcSlop, {"w":uptown}
addExits northEnd, {"n":edgeOfWorld, "s":uptown}
addExits hotelRoom, {"e":hotelBack, "w":northEnd}
addExits edgeOfWorld, {"s":northEnd}

// Grasslands
addExits grasslandsNearTown, {"e":inTown, "w":grasslandsBreeze}
addExits grasslandsBreeze, {"e":grasslandsNearTown, "w":grasslandsWind}
addExits grasslandsWind, {"e":grasslandsBreeze, "w":grasslandsNearPalace}
addExits grasslandsNearPalace, {"e":grasslandsWind}
addExits wizardsShack, {"e":grasslandsNearPalace}

// The gale near the palace (21) blows you back to town, unless you've
// calmed it by saying Nilrem's chant.  The calm lasts just long enough
// to walk west.
gale = makeThing("wind", ["gale", "air", "breeze"], strings.windDesc, grasslandsNearPalace)
gale.salient = false
gale.calm = 0   // 0 blowing; 1 half-chanted; 2 just calmed; 3 calm (this turn only)
gale.canGet = function
	printWrap "You'd need some sort of bottle you can close."
	return false
end function
gale.desc = function
	if self.calm >= 2 then return "The air is strangely, eerily still."
	return strings.windDesc
end function

gale.hear = function(said)
	said = plainWords(said)
	if self.calm == 0 and said.indexOf("frippin on jim jam") != null then
		printWrap "You feel power bubbling forth as you form the words..."
		self.calm = 1
	end if
	if self.calm == 1 and said.indexOf("footen on wazza") != null then
		printWrap "Suddenly, the air is calm!"
		self.calm = 2
		nilrem.chantHeard = true
	end if
end function

gale.tick = function
	if self.calm == 3 then
		self.calm = 0
		if Player.location == grasslandsNearPalace then
			printWrap "The wind picks up again, as suddenly as it had stopped."
		end if
	else if self.calm == 2 then
		self.calm = 3
	end if
end function
addDaemon gale

palaceNames = ["palace", "magnificent palace", "wizards palace", "tower", "towers"]
palaceWay = Exit.oneWay(grasslandsNearPalace, "w", wizardsShack)
palaceWay.altNames = palaceNames
palaceWay.desc = strings.palaceDescNear
palaceWay.invoke = function
	if gale.calm == 3 then return super.invoke
	if Player.heavyLoad then
		printWrap "The gale howls and tugs at you, but for once, the wind can't budge you."
		return super.invoke
	end if
	printWrap strings.galeBlowsBack
	goals.learn "gale"
	state.lastExit = self   // (Hans tumbles along with you)
	Player.moveTo grasslandsNearTown
	look
end function

// Forest and jungle.  29 SE leads into the spike pit (30), and only
// prayer gets you out (see Prayer, below), onto 55.  33 E drops you into
// the persontrap (34), and 33 S crosses the slowsand only once the vine
// bridges it (see The Navel Lint, below).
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

//----------------------------------------------------------------------
// The end of the game (new).  Cliff keeps the castle gate until you
// pass his quiz.  Past the courtyard is the castle hall, where the
// steel key opens the steel door to the guard room, and the mechanical
// room, whose controls are all red herrings: only Hans can open its
// vault door, to the Sleep Chamber, where the Baroness sleeps.
//----------------------------------------------------------------------

// The castle gate, south of the Castle Gate room: Cliff blocks it
castleGateway = Exit.connect(castleGate, "south", courtyard)
for g in castleGateway
	g.type = "gate"
	g.altNames = ["gate", "castle gate", "gateway"]
	g.closeable = false
	g.desc = "The castle gate: iron-bound oak, and in much better repair than anything else around here."
end for
castleGateway[0].altNames = castleGateway[0].altNames + ["castle"]
castleGateway[0].blocked = function
	if guard.quizPassed then return false
	if goals.alive then printWrap guard.named(strings.gateKnightOnly) else printWrap guard.named(strings.gateClosed)
	return true
end function
castleGateway[0].invoke = function
	if not self.blocked then super.invoke
end function
castleGateway[0].handleCommand = function(cmd, pass)
	if self.matches(["open", "unlock"], cmd) then
		if not self.blocked then printWrap guard.named("It's open.  Cliff is holding it for you.")
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The steel door between the castle hall and the guard room
makeDoor castleHall, "south", guardRoom, "steel door", ["steel door", "steel"],
  strings.steelDoorDesc, steelKey

fountain = makeScenery("fountain", ["dolphin", "stone dolphin", "basin"], strings.fountainDesc,
  courtyard, "It's carved out of one block of stone, and it's staying put.")
makeScenery "weeds", ["weed", "flagstones", "flagstone"],
  "Dandelions, mostly, and some thistles with ambitions.", courtyard,
  "You pull up a weed.  Thirty more wave at you mockingly, so you put it back."
makeScenery "table", ["oak table", "plates", "plate", "dust"], strings.hallTableDesc,
  castleHall, "It's twenty feet long and solid oak."
makeScenery "banners", ["banner", "sun", "suns"], strings.bannersDesc,
  castleHall, "They're hung far out of reach, up in the rafters."
makeScenery "chandelier", ["cobwebs", "cobweb", "shawl"],
  "An iron wheel of candle stubs, swathed in cobwebs.  Something up there has done well for itself.",
  castleHall, "It's hanging from the rafters, which is just as well."

// The vault door: no handle, no keyhole.  Hans knows the trick.
vaultDoors = Exit.connect(mechRoom, "south", sleepChamber)
for d in vaultDoors
	d.type = "vault door"
	d.altNames = ["vault door", "vault", "door", "round door", "steel vault door"]
	d.desc = strings.vaultDoorDesc
	d.open = false
	d.locked = true
	d.handleCommand = function(cmd, pass)
		if self.locked and (self.matches(["open", "unlock", "push", "pull", "knock on", "knock"], cmd) or
		  matchPrep("unlock", "with", cmd) or matchPrep("open", "with", cmd)) then
			printWrap strings.vaultNoHandle
			return true
		end if
		return super.handleCommand(cmd, pass)
	end function
	d.failureMsg = function
		if self.locked then return strings.vaultShut
		return super.failureMsg
	end function
end for
vaultDoor = vaultDoors[0]

// The contraption: all red herrings.  Fiddle with it long enough, and
// a fish appears on the display; then it turns red; then the narrator
// spells it out.
contraption = makeScenery("contraption", ["machine", "machinery", "controls",
  "control", "engineering", "walls", "wall"], strings.contraptionDesc, mechRoom,
  "It's built into the walls, and the walls are built into the castle.")
contraption.fiddles = 0
contraption.parts = []
plate = makeScenery("brass plate", ["plate", "instructions", "sign", "label",
  "german", "anleitung"], strings.plateDesc, mechRoom, "It's riveted to the wall.  Thoroughly.")
fiddleVerbs = ["turn", "twist", "spin", "rotate", "adjust", "set", "flip",
  "flick", "toggle", "throw", "pull", "push", "press", "tap", "hit", "bang",
  "kick", "poke", "punch", "move", "use", "operate", "work", "yank", "jiggle",
  "play with", "fiddle with", "twiddle", "tinker with", "mess with", "touch"]
addVerbs fiddleVerbs, true
addVerbs ["play", "fiddle", "tinker", "mess", "knock", "kiss", "shake"]

// Make a part of the contraption, named key (for its strings).
makePart = function(key, altNames)
	part = makeScenery(key, altNames, strings.get(key + "Desc", ""), mechRoom,
	  "It's bolted to the machinery, which is bolted to the wall.")
	part.key = key
	part.uses = 0
	part.handleCommand = function(cmd, pass)
		if self.matches(fiddleVerbs, cmd) then
			contraption.fiddle self
			return true
		end if
		return super.handleCommand(cmd, pass)
	end function
	contraption.parts.push part
	return part
end function
makePart "dials", ["dial", "knob", "knobs"]
makePart "switches", ["switch", "toggles", "toggle switch", "toggle switches", "lamps"]
makePart "levers", ["lever", "handle", "handles", "red knobs"]
makePart "buttons", ["button", "red button", "green button", "blue button", "yellow button"]
makePart "gauges", ["gauge", "needle", "needles", "meter", "meters"]
makePart "pipes", ["pipe", "valve", "valves", "wheel", "valve wheel", "steam"]
displayPart = makePart("display", ["displays", "screen", "screens", "readout",
  "monitor", "numbers", "glass", "fish", "herring", "red herring"])
displayPart.desc = function
	n = contraption.fiddles
	if n >= 14 then return strings.displayHerring
	if n >= 10 then return strings.displayRedFish
	if n >= 6 then return strings.displayFish
	return strings.displayNumbers
end function

contraption.fiddle = function(part)
	if part == null then part = self.parts[self.fiddles % self.parts.len]
	part.uses += 1
	self.fiddles += 1
	printWrap strings[part.key + "Fiddle" + (2 - part.uses % 2)]
	if self.fiddles == 6 then printWrap strings.herringFish
	if self.fiddles == 10 then printWrap strings.herringRed
	if self.fiddles == 14 then printWrap strings.herringNarrator
end function
contraption.handleCommand = function(cmd, pass)
	if self.matches(fiddleVerbs, cmd) then
		self.fiddle null
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
plate.handleCommand = function(cmd, pass)
	if self.matches("read", cmd) then
		self.describe
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// Hans reads the plate the turn he arrives, but opens the vault only
// when you ask him to (see hans.topicIn).
vault = {}
vault.hansHasSeen = false
vault.open = function
	printWrap strings.hansOpensVault
	vaultDoor.setLocked false
	vaultDoor.setOpen true
end function
vault.tick = function
	if not vaultDoor.locked or Player.location != mechRoom or hans.location != mechRoom then return
	if self.hansHasSeen then return
	printWrap strings.hansSeesVault
	self.hansHasSeen = true
end function
addDaemon vault
// Be generous about what counts as asking: with the vault still shut in
// front of him, any word that starts with one of these will do (so
// "unlocked", "mechanism"...), and so will these phrases.
vault.askStems = ["door", "vault", "open", "unlock", "lock", "mechani",
  "machin", "contrapt", "control", "engineer", "instruct", "plate", "sign",
  "german", "anleitung", "read", "knock", "handle", "dial", "knob", "switch",
  "lever", "button", "gauge", "pipe", "valve", "display", "gadget", "device",
  "work", "fix", "solve", "help"]
vault.askPhrases = ["go ahead",
  "get in", "let us in", "let me in", "get through", "your turn"]
vault.isAsked = function(said)
	words = plainWords(said)
	if words.indexOf("do ") == 0 then return true   // ("do it": by now, "it" may be a name)
	for w in words.split
		for stem in self.askStems
			if w.indexOf(stem) == 0 then return true
		end for
	end for
	for phrase in self.askPhrases
		if (" " + words + " ").indexOf(" " + phrase + " ") != null then return true
	end for
	return false
end function
hans.topicIn = function(text)
	if self.location == mechRoom and vaultDoor.locked and vault.isAsked(text) then return "vault"
	return super.topicIn(text)
end function
hans.addSpeech ["open", "door", "vault", "vault door", "instructions", "plate",
  "contraption", "machine", "german"], function
	if hans.location != mechRoom then
		// some other door, if there is one
		door = null
		for ex in hans.location.contents
			if not (ex isa Exit) or not ex.closeable or ex.type.indexOf("door") == null then continue
			if door == null or ex.locked then door = ex
		end for
		if door == null then return """Vat door?"" says Hans, looking around."
		if door.locked and not hans.isFree then return strings.hansDoorChained
		if door.locked then return """Is locked,"" says Hans, giving the " + door.type + " a kick.  ""Und now mein foot hurts."""
		return """Is not locked,"" says Hans.  ""You are ze one mit ze hands free."""
	end if
	if not vaultDoor.locked then return """Is open already!"" says Hans, beaming."
	vault.open
	return null
end function

// The Baroness, asleep (until the ending, below)
sleepChamber.desc = strings.sleepChamberDesc
makeScenery "bed", ["canopy", "curtains", "pillow", "covers"], strings.bedDesc,
  sleepChamber, "The Baroness is on it."
// Her answer to the verse on the dungeon wall
headboard = makeScenery("headboard", ["head board", "carving", "carvings", "verse",
  "poem", "writing", "letters", "inscription", "lines"], "", sleepChamber,
  "It's attached to the bed, and the Baroness is on the bed.")
headboard.desc = function
	if dungeonWall.cleaned then return strings.headboardDesc + "  " + strings.headboardKnown
	return strings.headboardDesc + "  " + strings.headboardUnknown
end function
headboard.handleCommand = function(cmd, pass)
	if self.matches("read", cmd) then
		self.describe
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
makeScenery "candles", ["candle", "sconces", "sconce"],
  "Tall white candles, burning without flickering, and without getting any shorter.",
  sleepChamber, "They're fixed in their sconces, and you'd rather not break the spell."
constance = makePerson("Baroness", ["baroness", "constance", "baroness constance", "lady",
  "woman", "sleeper", "princess", "her"], strings.constanceDesc, sleepChamber)
constance.introDesc = strings.constanceIntro
constance.descInRoom = function
	if ending.awake then return "Baroness Constance is sitting up on the bed, wide awake, looking at you."
	if not self.seen then return super.descInRoom
	return "Baroness Constance sleeps on the bed."
end function
constance.canGet = function
	printWrap "Better not.  She might wake up, and then how would you explain it?"
	return false
end function
constance.talk = function(said=null)
	printWrap strings.constanceSleeps
end function
constance.respondTo = function(topic)
	self.talk
	return true
end function
constance.topicIn = function(text)
	return "!asleep"
end function
constance.order = function(order)
	self.talk
end function
constance.contain = function(obj)
	printWrap "She's asleep.  It can wait."
end function
constance.handleCommand = function(cmd, pass)
	if self.matches(["kiss"], cmd) then
		printWrap strings.constanceKiss
		return true
	end if
	if self.matches(["wake", "wake up", "shake", "poke", "nudge", "tickle"], cmd) then
		self.talk
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

//----------------------------------------------------------------------
// The ending.  In the Sleep Chamber, say the promise ("once a knight,
// forever your knight") and the Baroness wakes.  Then a scene plays, a
// step a turn: the brooch, Biscuit, what it means, and the close.  It's
// interactive, but not a puzzle: mention something we know (see
// ending.topics) and she answers that instead; anything else plays the
// next step that hasn't happened; leaving goes straight to the close.
//----------------------------------------------------------------------
ending = {}
ending.awake = false
ending.done = {}          // steps and topics that have been played -> true
ending.holdingHands = false

// Print these strings, as paragraphs with a blank line between them.
ending.tell = function(keys)
	for i in keys.indexes
		if i > 0 then print
		printWrap guard.named(strings[keys[i]])
	end for
end function

// Things to talk about, in the order we look for them: [key, words].
// "brooch" and "biscuit" are steps in the script; the rest each have
// a string named "ending" + the key, and are answered once.
ending.topics = [
  ["Biscuit", ["biscuit", "biscuits", "horse", "statuette", "statue", "bookend"]],
  ["Brooch", ["brooch", "broach", "sold", "sell", "pawn", "pawned", "lost", "gift", "token", "brain"]],
  ["Biscuit", ["gift", "token"]],
  ["Kiss", ["kiss", "kissing"]],
  ["Marry", ["marry", "married", "marriage", "wedding", "wife", "husband", "propose"]],
  ["Love", ["love", "loved"]],
  ["Hans", ["hans"]],
  ["Cliff", ["cliff", "guard", "pay", "wages"]],
  ["Baron", ["baron", "father", "dad"]],
  ["Verse", ["verse", "poem", "headboard", "carving", "carvings", "once knight", "forever your knight"]],
  ["Wizard", ["wizard", "spell", "sleep", "asleep"]],
  ["Dead", ["skeleton", "dead", "died", "bones", "dungeon"]],
  ["Late", ["late", "sorry", "fifty", "50", "years", "time"]],
  ["Age", ["age", "old", "beautiful", "thirty eight", "thirtyeight", "38"]],
  ["Hello", ["hello", "hi"]]]

ending.mentions = function(text, phrases)
	text = " " + plainWords(text) + " "
	for phrase in phrases
		if text.indexOf(" " + phrase + " ") != null then return true
	end for
	return false
end function
ending.isPromise = function(cmd)
	return self.mentions(cmd, ["once knight", "forever your knight"])   // ("a" is dropped)
end function

// Something she can answer in cmd, that she hasn't yet, or null.
ending.topicIn = function(cmd)
	for t in self.topics
		if self.done.hasIndex(t[0]) or not self.mentions(cmd, t[1]) then continue
		if t[0] == "Hans" and hans.location != sleepChamber then continue
		return t[0]
	end for
	verb = cmd.split[0]
	if ["give", "show", "hand", "offer"].indexOf(verb) != null and not self.done.hasIndex("Give") then
		for item in Player.contents
			if self.mentions(cmd, [item.name] + item.altNames) then return "Give"
		end for
	end if
	// just her name, or TALK TO CONSTANCE
	if ["say", "talk", "speak", "constance", "baroness"].indexOf(verb) != null and
	  not self.done.hasIndex("Hello") and self.mentions(cmd, ["constance", "baroness", "her"]) then return "Hello"
	return null
end function

ending.isLeaving = function(cmd)
	if directions.indexOf(cmd) != null then return true
	if ["go", "leave", "exit", "flee", "run", "walk", "out", "enter", "escape"].indexOf(cmd.split[0]) != null then return true
	if self.mentions(cmd, ["lets go", "lets leave"]) then return true
	return communicator.location == Player and communicator.isOpen and transporter.request(cmd) == "up"
end function

ending.wake = function
	self.awake = true
	Player.eyeCover = null
	state.dropRest = true   // (the promise may be split at its comma)
	self.tell ["endingWake1", "endingWake2", "endingWake3"]
end function

// The steps of the script
ending.brooch = function(raised)
	self.done.Brooch = true
	if raised then
		self.tell ["endingBroochRaised", "endingBroochLaugh"]
		return
	end if
	self.holdingHands = true
	if self.done.hasIndex("Biscuit") then first = "endingBroochAfterBiscuit" else first = "endingBroochAsked"
	self.tell [first, "endingBroochSold", "endingBroochLaugh"]
end function
ending.biscuit = function(raised)
	self.done.Biscuit = true
	if raised then
		self.tell ["endingBiscuitRaised1", "endingBiscuitRaised2"]
	else
		self.tell ["endingBiscuit1", "endingBiscuit2"]
	end if
end function
ending.meaning = function
	self.done.Meaning = true
	last = "endingMeaning4"
	if not self.holdingHands then last = "endingMeaning4TakesHand"
	keys = ["endingMeaning1", "endingMeaning2", "endingMeaning3", last]
	if hans.location == sleepChamber then keys.push "endingHansSniffs"
	self.tell keys
end function
ending.close = function(leaving)
	if leaving then keys = ["endingLeave"] else keys = ["endingClose1"]
	keys.push "endingClose2"
	if not self.done.hasIndex("Cliff") then keys.push "endingClosePay"
	keys.push "endingClose3"
	self.tell keys
	print
	print "      *** THE END ***"
	print
	scoring.awardOnce "ending", 50, "keeping your promise"
	print
	printWrap strings.endingSummary.replace("{score}", str(state.score)).replace("{max}", str(state.maxScore)).replace("{turns}", str(state.turns))
	win
end function
ending.nextStep = function
	if not self.done.hasIndex("Brooch") then
		self.brooch false
	else if not self.done.hasIndex("Biscuit") then
		self.biscuit false
	else if not self.done.hasIndex("Meaning") then
		self.meaning
	else
		self.close false
	end if
end function

sleepChamber.intercept = function(cmd)
	words = cmd.split
	if not ending.awake then
		if ending.isPromise(cmd) then
			ending.wake
			return true
		end if
		if words[0] == "recite" then
			if dungeonWall.cleaned then ending.wake else printWrap strings.endingCantRecite
			return true
		end if
		return false
	end if
	// these work as usual, and don't move the scene along
	if ["inventory", "inv", "score", "help", "quit", "diagnose", "status",
	  "cheat"].indexOf(words[0]) != null then return false
	if ending.isLeaving(cmd) then
		ending.close true
		return true
	end if
	topic = ending.topicIn(cmd)
	if topic == "Brooch" then
		ending.brooch true
	else if topic == "Biscuit" then
		ending.biscuit true
	else if topic != null then
		ending.done[topic] = true
		printWrap strings["ending" + topic]
	else
		ending.nextStep
	end if
	return true
end function

//----------------------------------------------------------------------
// The spike pit and prayer.  Walk SE from the gloomy forest path (29)
// and you're impaled in a pit with no way out.  Pray, and Mercury heals
// you, hands you the healing elixir (the note's first ingredient), and
// sets you on a new path (55); 29 SE leads there from then on.  Praying
// anywhere else first gets you a scolding, and after that only the pit
// gets an answer.  (The original worked the same way: the "one prayer"
// is not a trap, as the pit prayer is always answered.)
//----------------------------------------------------------------------

pitWay = Exit.oneWay(forestGloom, "se", pit)
pitWay.invoke = function
	if refEquals(self.dest, pit) then
		if match(["jump", "leap", "dive"], state.lastCommand) then
			printWrap "You take a running jump.  It isn't far enough."
		end if
		printWrap "You get a sudden, painful sinking feeling..."
		print
	end if
	super.invoke
end function

spikes = makeScenery("spikes", ["spike", "pit", "trap", "walls"],
  "The spikes are long, sharp, and in several cases sticking through you.",
  pit, "They're firmly planted, and so, for the moment, are you.")
spikes.plural = true

// Thrash around long enough, and if you've met the evangelist, the
// narrator wonders (once) what he'd say.  That's the only hint; if you
// haven't met him, you're on your own.  Looking, waiting and praying
// aren't thrashing.
pit.thrashing = 0      // commands tried in vain
pit.thrashLimit = 6
pit.nudged = false
pit.intercept = function(cmd)
	if ["look", "examine", "read", "search", "inventory", "inv", "wait", "pray",
	  "diagnose", "status", "cheat", "exits"].indexOf(cmd.split[0]) == null then self.thrashing += 1
	return false
end function
pit.nudge = function
	if Player.location != self or self.nudged or not evangelist.accosted then return
	if self.thrashing < self.thrashLimit then return
	self.nudged = true
	printWrap "You wonder what the evangelist would have to say about this."
end function
pit.commandFailed = function(cmd)
	self.nudge
end function
pit.tick = function
	self.nudge
end function
addDaemon pit

// No way out but up, and you're in no shape to climb
pit.handleCommand = function(cmd, pass)
	words = cmd.split
	if words[0] == "hook" and words.len > 1 then
		printWrap "There's nothing up there to catch on, and you're in no position to lean."
		return true
	end if
	if directions.indexOf(cmd) != null or ["go", "climb", "exit", "leave",
	  "escape", "jump"].indexOf(words[0]) != null or
	  (words[0] == "get" and words.len > 1 and ["out", "off", "up"].indexOf(words[1]) != null) or
	  (["pull", "push", "remove", "break", "bend", "move"].indexOf(words[0]) != null and
	  words.len > 1 and ["spikes", "spike", "off", "out"].indexOf(words[-1]) != null) then
		printWrap "Impaled as you are, you aren't going anywhere.  There seems to be no way out."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

elixir = makeThing("flask of healing elixir", ["elixir", "elixer", "flask",
  "healing elixir", "flask of elixir", "goop", "swill"], strings.elixirDesc, null)
elixir.handleCommand = function(cmd, pass)
	if self.matches(["drink", "quaff", "sip", "taste"], cmd) then
		printWrap "Mercury said you might need it later.  Best to save it."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

prayer = {}
prayer.used = 0   // 0: not yet; 1: wasted on a scolding; 2: answered in the pit

prayer.pray = function(rest)
	target = plainWords(rest).replace("to ", "")
	if ["programmer", "joe", "joe strout", "strout", "the programmer"].indexOf(target) != null then
		printWrap strings.prayProgrammer
		return
	end if
	if target == "infocom" then
		printWrap strings.prayInfocom
		return
	end if
	inPit = Player.location == pit
	if self.used == 2 or (self.used == 1 and not inPit) then
		printWrap "Your prayers go unanswered."
		return
	end if
	printWrap strings.mercuryArrives
	print
	printWrap strings.mercuryDesc
	print
	if not inPit then
		self.used = 1
		printWrap strings.mercuryScolds
		return
	end if
	self.used = 2
	self.healedTurn = state.turns
	printWrap strings.mercuryHeals
	elixir.moveTo Player
	pitWay.dest = grassyPath
	print
	scoring.awardOnce "elixir", 15, "getting the healing elixir"
	print
	Player.moveTo grassyPath
	look
	if hans.location == pit then
		hans.moveTo grassyPath
		printWrap "Hans is here too, patting himself all over for holes and finding none."
	end if
end function
prayer.healedTurn = -100

// How you look ("examine me"): what a mirror here shows (a thing with
// showsPlayer set), or else what you can see by looking down.
Thing.showsPlayer = false
Player.desc = function
	if self.location == pit then return strings.selfImpaled
	if not (self.location == hotelRoom and hotelRoom.hidden) then
		for item in self.location.contents
			if item isa Thing and item.showsPlayer then return item.desc
		end for
	end if
	if suit.worn then return strings.selfSuit
	if guard.quizPassed then
		s = strings.selfOssian
	else if goals.alive then
		s = strings.selfAlive
	else if self.hasSkin then
		s = strings.selfSkin
	else if gnolan.doneWorking then
		s = strings.selfZombie
	else
		s = strings.selfBones
	end if
	// (the skin, worn before your flesh is back, just hangs on you)
	clothes = []
	for item in [robe, skin, gauntlets]
		if item.worn then clothes.push item.name
	end for
	if not clothes then return s.replace("{Looking}", "Looking down at yourself")
	last = clothes.pop
	if clothes then last = clothes.join(", ") + " and " + last
	return s.replace("{Looking}", "Peeking under your " + last)
end function

// How you feel
Player.diagnose = function
	if self.location == pit then
		printWrap "Well, with spikes sticking through your body, I'm afraid you're in pretty bad shape."
	else if goals.alive then
		printWrap "You feel alive.  Gloriously, ordinarily alive, with a pulse and everything."
	else if state.turns - prayer.healedTurn < 10 then
		printWrap "You feel, well, pretty OK.  In fact, darn good.  Better than that, even, almost; but I won't go on."
	else if self.hasSkin then
		printWrap "You feel like a zombie in a nice new skin.  Better, but not yet alive."
	else if gnolan.doneWorking then
		printWrap "You feel like a zombie.  Your flesh is a little raw."
	else
		printWrap "You feel like an undead skeleton."
	end if
end function

//----------------------------------------------------------------------
// The serpent, in the Dead End (28).  The turn you arrive it spits at
// your eyes; the next turn, if you're still there, it bites, and you
// die.  If it blinds you, you can't find your way out in time.  Hold
// the shot glasses over your eyes and it spits into them instead: that
// is the Poison Saliva (14 points).  Then leave at once.  Warnings: the
// hissing heard from the narrow path (27), and a blinded monkey the
// first time you're there.
//----------------------------------------------------------------------

serpent = makePerson("serpent", ["sserpent", "snake", "creature", "tail",
  "head", "tongue"], strings.serpentDesc, deadEnd)
serpent.salient = false   // the room description has it
serpent.turnsHere = 0     // turns the player has been in the Dead End
serpent.blinded = false   // it spat in the player's eyes
serpent.monkeyGone = false
serpent.canGet = function
	printWrap "It's ten feet tall, and you're not."
	return false
end function
serpent.talk = function(said=null)
	printWrap "The serpent hisses.  It's not much of a conversationalist."
end function
serpent.dontKnow = function(topic)
	self.talk
end function
serpent.contain = function(obj)
	printWrap "The serpent isn't interested in the " + obj.name + ".  It's interested in you."
end function
serpent.handleCommand = function(cmd, pass)
	if not self.blinded then return super.handleCommand(cmd, pass)
	if ["rub", "wipe", "uncover"].indexOf(cmd.split[0]) != null then
		printWrap "Rubbing only works the venom in deeper."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
serpent.tick = function
	if Player.location == jungleNarrow and not self.monkeyGone then
		self.monkeyGone = true
		printWrap strings.blindMonkey
	end if
	if Player.location != deadEnd then
		self.turnsHere = 0
		if self.blinded then
			self.blinded = false
			printWrap "Blinking furiously, you find your sight slowly coming back."
			look
		end if
		return
	end if
	self.turnsHere += 1
	if self.turnsHere == 1 and Player.eyeCover then
		die "You never see what hit you, but it feels like fangs..."
	else if self.turnsHere > 1 then
		if self.blinded then
			die "You never see what hit you, but it feels like fangs..."
		else
			die strings.serpentBites
		end if
	else if suit.worn and not glasses.worn then
		// (the visor saves your eyes, but wastes the saliva)
		printWrap strings.serpentVisor
	else if not glasses.worn then
		printWrap strings.serpentBlinds
		if Player.has(umbrella) and umbrella.isOpen then printWrap strings.serpentUmbrella
		self.blinded = true
	else
		printWrap strings.serpentSpitsInGlasses
		saliva.moveTo glasses
		glasses.takeOff   // (full, they come down by themselves)
		scoring.awardOnce "saliva", 14, "catching the serpent's saliva"
	end if
end function
addDaemon serpent

saliva = makeThing("poison saliva", ["saliva", "venom", "spit", "drops",
  "poison"], strings.salivaDesc, null, Liquid)
saliva.handleCommand = function(cmd, pass)
	if self.matches(["drink", "quaff", "sip", "taste"], cmd) then
		printWrap "That would be a very bad idea, even for someone who's already dead."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// "cover eyes with glasses" (or with something else, which is the
// right idea but won't do)
coverEyes = function(cmd)
	objs = matchPrep("cover", "with", cmd)
	what = cmd[5:].trim
	if objs then what = objs[0]
	if ["eyes", "my eyes", "eye", "face", "my face", "eye sockets", "sockets"].indexOf(what) == null then
		if what then printWrap "You can't cover that." else printWrap "Cover what?"
		if not what then state.pendingVerb = "cover"
		return true
	end if
	if not objs then
		printWrap "What do you want to cover your eyes with?"
		state.pendingVerb = "cover eyes with"
		return true
	end if
	if Player.eyeCover or glasses.worn or (suit.worn and suit.isCalled(objs[1])) then
		printWrap "Your eyes are already covered."
		return true
	end if
	if ["hand", "hands", "my hands", "fingers"].indexOf(objs[1]) != null then
		if gauntlets.worn then
			Player.eyeCover = gauntlets
			printWrap "You clap your gauntleted hands over your eyes.  You can't see a thing."
		else
			printWrap "Your fingers are mostly gaps.  You can see right through them."
		end if
		return true
	end if
	tool = Player.findObj(objs[1], true)
	if not tool or not Player.has(tool) then
		printWrap "You don't have any " + objs[1] + "."
	else if refEquals(tool, glasses) then
		state.it = glasses.name
		Player.wearCommand "wear shot glasses"
	else if tool.coversEyes then
		state.it = tool.name
		Player.eyeCover = tool
		if refEquals(tool, robe) and robe.worn then
			printWrap "You pull the robe's hood down over your eyes.  You can't see a thing."
		else
			printWrap "Okay, the " + tool.name + " now completely cover" + tool.verbS("") + " your eyes.  You can't see a thing."
		end if
	else
		state.it = tool.name
		printWrap "You can't cover your eyes with that."
	end if
	return true
end function

// Your eyes are covered by Player.eyeCover (the robe or gauntlets; not
// the glasses, which you can see through), or the serpent blinded you.
Player.eyeCover = null
Player.canSee = function
	if serpent.blinded then return false
	if self.eyeCover and not self.has(self.eyeCover) then self.eyeCover = null
	return self.eyeCover == null
end function
// Taking off (or lowering) what covers your eyes uncovers them.
isUncovering = function(cmd)
	if not Player.eyeCover then return false
	words = cmd.split
	if ["remove", "lower", "doff", "take"].indexOf(words[0]) == null then return false
	return Player.eyeCover.isCalled(words[1:].join.replace("off ", "").replace(" off", ""))
end function

uncoverEyes = function(cmd)
	what = cmd[7:].trim
	if what and ["eyes", "my eyes", "eye", "face", "my face"].indexOf(what) == null then
		printWrap "There's nothing covering that!"
	else if Player.eyeCover then
		Player.eyeCover = null
		printWrap "You can see once again."
		look
	else if glasses.worn then
		glasses.takeOff
	else
		printWrap "There's nothing covering your eyes!"
	end if
	return true
end function

// Hills and mountains.  The volcano (47-49) is reached by the umbrella
// flight, and the mountain top (50) by the transporter.
addExits foothills, {"e":hillsBelowCave, "w":castleGate, "ne":midHills}
addExits hillsBelowCave, {"w":foothills, "u":caveEntrance}
addExits midHills, {"n":fissure, "sw":foothills}
addExits fissure, {"s":midHills, "ne":cliffBase}
addExits cliffBase, {"n":cave, "w":hotelBack, "sw":fissure}
addExits hotelBack, {"e":cliffBase, "w":hotelRoom}
addExits cave, {"s":cliffBase}
addExits caveEntrance, {"d":hillsBelowCave}   // (E, past the guards, is below)
addExits volcano, {"d":magma}
addExits magma, {"w":magmaWest, "u":volcano}
addExits magmaWest, {"e":magma, "w":fissure}
addExits mountainTop, {"d":midHills}

// The spaceship, reached only by transporter (its platform, north in
// 53, beams you back down; see the communicator, below)
addExits locker, {"e":corridor}
addExits corridor, {"e":transporterRoom, "w":locker}
addExits transporterRoom, {"w":corridor}

//----------------------------------------------------------------------
// Ugo the caveman, in his cave (54).  His furniture is rocks, and he
// won't let you take one, until you give him the toothbrush.  Then
// he offers you your pick: pillow rock, bed rock or chair rock (SAY,
// ASK UGO FOR, or GET it).  The bed rock is the note's "1 lb. Bedrock";
// give back a wrong one and pick again.  Every rock is heavy: you lug
// it (see Player.travelMsg), you can't take it uphill (an exit with a
// steepMsg), and the palace gale can't blow you back.
//----------------------------------------------------------------------

// The exit from room going dir, or null
exitOf = function(room, dir)
	for item in room.contents
		if item isa Exit and item.name == dir then return item
	end for
	return null
end function

ugo = makePerson("Ugo", ["ugo", "caveman", "cave man", "man"], strings.ugoDesc, cave)
ugo.a = ""
ugo.introDesc = strings.ugoIntro
ugo.gifted = false   // he has the toothbrush
ugo.owed = false     // you may pick a rock
ugo.descInRoom = function
	if not self.seen then return super.descInRoom
	if self.gifted then return "Ugo is here, admiring his teeth in the back of a beer can."
	return "Ugo is here, picking at his teeth with a twig."
end function
ugo.talk = function(said=null)
	if self.owed then
		printWrap """You pick!"" says Ugo.  ""Pillow rock, bed rock, chair rock?"""
	else
		printWrap """Ugo buga,"" says Ugo, thumping his chest."
	end if
end function
ugo.dontKnow = function(topic)
	printWrap """Ugo buga,"" says Ugo, with a shrug."
end function
ugo.addSpeech ["teeth", "tooth", "toothbrush", "brush", "mouth", "breath"], function
	if ugo.gifted then return "Ugo grins hugely, to show off his teeth.  ""Teeth good!"""
	return strings.ugoTeeth
end function
ugo.addSpeech ["ugo buga", "buga"], """Ugo buga!"" says Ugo, delighted.  At last, someone who speaks his language."
ugo.addSpeech ["cave", "home", "fire", "fireplace", "paintings", "beer", "cans"],
  """Ugo home,"" says Ugo, proudly.  ""Nice home."""
ugo.addSpeech ["rock", "rocks", "furniture", "stone", "stones", "gift", "trade"], function
	if ugo.owed then return """You pick!"" says Ugo.  ""Pillow rock, bed rock, chair rock?"""
	return """Ugo rock!"" says Ugo, and pats each in turn.  ""Bed rock.  Pillow rock.  Chair rock.  Ugo rock!"""
end function

// Hand over a rock, if you're owed one.  (Returns nothing; prints.)
ugo.giveRock = function(rock)
	if Player.heavyLoad then
		printWrap "Your arms are full with the " + Player.heavyLoad.name + " already."
	else if self.owed then
		self.owed = false
		rock.yours = true
		rock.salient = true
		rock.moveTo Player
		printWrap strings.ugoGivesRock.replace("ROCK", rock.name)
		printWrap """Ugo " + rock.ugoDoesWithout + ","" he says with a shrug.  ""Ugo tough."""
		if refEquals(rock, bedRock) then scoring.awardOnce "bedrock", 10, "getting the bed rock"
	else if self.gifted then
		printWrap """One gift, one rock,"" says Ugo firmly."
	else
		printWrap "Ugo grabs your arm.  ""Ugo rock!"" he growls."
	end if
end function

ugo.contain = function(obj)
	if refEquals(obj, toothbrush) and not self.gifted then
		obj.moveTo self
		self.gifted = true
		self.owed = true
		self.desc = strings.ugoDescBrushed
		printWrap strings.ugoGetsToothbrush
	else if obj.hasIndex("yours") and obj.yours then
		obj.yours = false
		obj.salient = false
		obj.moveTo cave
		self.owed = true
		printWrap strings.ugoTakesBack.replace("ROCK", obj.name)
	else
		printWrap """Ugo buga,"" says Ugo, and shakes his head."
	end if
end function

makeScenery "furniture", ["rocks", "stones", "stone furniture"], strings.caveRocksDesc,
  cave, "Which one?  There's a pillow rock, a bed rock and a chair rock."

// A heavy rock of Ugo's
Thing.heavy = false
makeRock = function(name, altNames, desc)
	rock = makeThing(name, altNames, desc, cave)
	rock.heavy = true
	rock.a = "the"        // (there's only the one)
	rock.size = 1000   // too big to put in anything
	rock.salient = false
	rock.yours = false
	rock.canGet = function
		if Player.heavyLoad then
			printWrap "Your arms are full with the " + Player.heavyLoad.name + " already."
			return false
		end if
		if self.yours or self.location != cave then return true
		ugo.giveRock self
		return false
	end function
	ugo.addSpeech [name, name.split[0]], function
		ugo.giveRock rock
	end function
	return rock
end function
bedRock = makeRock("bed rock", ["bedrock", "bed", "rock", "slab", "stone"], strings.bedRockDesc)
pillowRock = makeRock("pillow rock", ["pillow", "rock", "stone"], strings.pillowRockDesc)
chairRock = makeRock("chair rock", ["chair", "rock", "stone", "block"], strings.chairRockDesc)
bedRock.desc = function
	if goals.knows("note") then return strings.bedRockDesc + "  " + strings.bedRockNote
	return strings.bedRockDesc
end function
bedRock.ugoDoesWithout = "sleep on floor"
pillowRock.ugoDoesWithout = "sleep on arm"
chairRock.ugoDoesWithout = "sit on floor"

// The heavy thing you're carrying, or null
Player.heavyLoad = function
	for item in self.contents
		if item.heavy then return item
	end for
	return null
end function
Player.canPass = function(exit)
	// under the hotel bed, walking anywhere just brings you out
	if hotelRoom.hidden and self.location == hotelRoom then
		hotelRoom.comeOut
		return false
	end if
	rock = self.heavyLoad
	if rock == null or not exit.steepMsg then return true
	printWrap exit.steepMsg.replace("ROCK", rock.name)
	return false
end function
Player.travelMsg = function(exit)
	rock = self.heavyLoad
	if rock == null then return null
	return "You lug the " + rock.name + " " + exit.name + "."
end function

// Ways you can't lug a rock
Exit.steepMsg = null
exitOf(hillsBelowCave, "up").steepMsg = "Lug the ROCK up that steep mountain path?  Not with these bones, you won't."
exitOf(treeBase, "up").steepMsg = "You can't climb a tree with the ROCK in your arms."
exitOf(hotelBack, "west").steepMsg = "Up the fire escape with the ROCK?  It would come down like a house of cards, and so would you."

//----------------------------------------------------------------------
// The Tribal Village (32).  The tribe's oak tree is carved with
// equations, the last one unsolved: "E = ?".  Say "E = mc^2" and the
// tribe falls to arguing about it (10 points).  While they argue, you
// can take the ornament from the tree: it's the communicator.  Take it
// before, and the warriors kill you; still be there when they settle
// the argument (nine turns on), and they adopt you for life.  If
// they settle it while you're away, they're on guard again, until
// you start them off once more.
//----------------------------------------------------------------------

chief = makePerson("chief", ["tribal chief", "throne", "beads"],
  strings.chiefDesc, village)
chief.introDesc = strings.chiefDesc + "  " + strings.tribeIntro
chief.argument = 0   // turns since you started the argument (0: none)
chief.started = false   // you've started it once
chief.descInRoom = function
	if not self.seen then return super.descInRoom
	if self.argument then return "The whole tribe is arguing about your formula, the chief loudest of all.  Even the warriors have stopped dancing to join in."
	return "The chief sits on his throne, the warriors dance around the bonfire, and the tribespeople watch you with mild interest."
end function
chief.canGet = function
	printWrap "The warriors would have something to say about that, mostly with knives."
	return false
end function
chief.contain = function(obj)
	printWrap "The chief turns the " + obj.name + " over in his hands.  ""Undefined,"" he says, and hands it back."
end function
chief.talkMsgs = [
  "The chief nods gravely.  ""Sin^2 x + cos^2 x,"" he says, and you can't argue with that.",
  """Pi r squared,"" says the chief, waving at the huts.  ""Pi r squared!""",
  "The chief taps his temple.  ""dy/dx,"" he says meaningfully.",
  """Sqr (7) * tan (43pi - log (1)),"" the chief says, quite feelingly."]
chief.talk = function(said=null)
	if self.argument then
		printWrap "The chief waves you off.  ""E = mc^3!"" he shouts at a warrior."
	else
		super.talk
	end if
end function
chief.dontKnow = function(topic)
	printWrap "The chief shrugs.  ""Sqr (-1),"" he says.  It's imaginary, apparently."
end function
chief.addSpeech ["tree", "oak", "carvings", "carving", "equations",
  "equation", "e", "e equals"],
  """E = ?"" says the chief sadly, pointing to the bottom of the tree."
chief.addSpeech ["e mc2", "emc2", "mc2", "mc 2", "e mc 2", "mc squared",
  "e mc squared", "e equals mc squared", "e equals mc2", "e is mc2",
  "speed of light squared"], function
	chief.solve
end function
chief.addSpeech ["ornament", "trinket", "device", "communicator"],
  "The chief gazes up at the ornament and sighs happily.  ""Lim x -> infinity,"" he murmurs."
chief.addSpeech ["warriors", "chant", "chanting", "y mx b", "dance", "dancing"],
  """Y = mx + b,"" says the chief, nodding at the warriors.  ""Y = mx + b."""
chief.addSpeech ["tribe", "village", "huts", "people", "tribespeople", "bonfire", "fire"],
  "The chief spreads his arms to take in the whole village.  ""Sum, n = 1 to infinity, of 1/2^n,"" he says.  ""One!"""

// His opening remark does come to zero
chief.addSpeech ["0", "zero", "nothing"], function
	if chief.argument then return "The chief waves you off.  ""E = mc^3!"" he shouts at a warrior."
	return strings.chiefZero
end function

// You said "E = mc^2" (or the like) in the village.
chief.solve = function
	if self.argument then
		printWrap "Nobody can hear you over the arguing."
		return
	end if
	self.argument = 1
	if self.started then
		printWrap strings.tribeArguesAgain
	else
		printWrap strings.tribeArgues
	end if
	self.started = true
	scoring.awardOnce "emc2", 10, "solving the tribe's equation"
end function

chief.tick = function
	if not self.argument then return
	self.argument += 1
	here = (Player.location == village)
	if self.argument >= 10 then
		if here then die strings.tribeAdopts else self.argument = 0
		return
	end if
	if not here then return
	msgs = [null, null, null,
	  "The tribespeople's discussion is becoming quite heated.",
	  "In fact, they seem to be arguing.",
	  "Yes, they ARE, in fact, arguing.",
	  "About the validity of your statement, I think."]
	if self.argument < msgs.len then
		printIfNonEmpty msgs[self.argument]
	else
		printWrap "The people of the tribe continue to argue heatedly."
	end if
end function
addDaemon chief

warriors = makePerson("warriors", ["warrior", "knives", "knife", "bows",
  "darts", "straws"], strings.warriorsDesc, village)
warriors.descInRoom = null
warriors.canGet = function
	printWrap "Each of them is seven feet tall, and armed.  Perhaps not."
	return false
end function
warriors.talk = function(said=null)
	if chief.argument then
		printWrap "The warriors are arguing too, waving their knives for emphasis."
	else
		printWrap """Y = mx + b, hey!"" chant the warriors, ignoring you.  ""Y = mx + b!"""
	end if
end function
warriors.dontKnow = function(topic)
	self.talk
end function
warriors.contain = function(obj)
	printWrap "A warrior looks the " + obj.name + " over and shakes his head.  ""No slope,"" he says."
end function

tribespeople = makePerson("tribespeople", ["tribesmen", "tribe", "people",
  "villagers", "natives"], strings.tribespeopleDesc, village)
tribespeople.descInRoom = null
tribespeople.canGet = function
	printWrap "There are far too many of them."
	return false
end function
tribespeople.talk = function(said=null)
	if chief.argument then
		printWrap "Nobody pays you any attention; they're all too busy arguing."
	else
		printWrap "They watch you with mild interest."
	end if
end function
tribespeople.dontKnow = function(topic)
	self.talk
end function
tribespeople.contain = function(obj)
	printWrap "They watch you with mild interest, but don't take the " + obj.name + "."
end function

// The chief's shades look like just the thing for the serpent, so say
// firmly that they aren't.
shades = makeScenery("shades", ["sunglasses", "dark glasses", "chiefs shades", "chiefs sunglasses"],
  strings.shadesDesc, village, strings.shadesNoGet)
shades.plural = true
shades.a = "some"
shades.handleCommand = function(cmd, pass)
	objs = matchPrep(["get", "take", "remove", "pull"], "from", cmd)
	if not objs then objs = matchPrep(["get", "take", "pull"], "off", cmd)
	if self.matches(["remove", "pull off", "take off", "wear"], cmd) or (objs and self.isCalled(objs[0])) then
		state.it = self.name
		self.canGet
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The tree, its carvings, and the ornament
readable = function(thing, text)
	thing.readText = text
	thing.handleCommand = function(cmd, pass)
		if self.matches("read", cmd) then
			printWrap self.readText
			return true
		end if
		return super.handleCommand(cmd, pass)
	end function
end function
oakTree = makeScenery("tree", ["oak", "oak tree", "trunk", "huge oak tree"],
  strings.treeDesc, village, "It's a huge oak tree.  You'd need a bigger pocket.")
readable oakTree, strings.carvingsDesc
carvings = makeScenery("carvings", ["carving", "equations", "equation",
  "formulas", "formula"], strings.carvingsDesc, village,
  "They're carved into the tree.")
readable carvings, strings.carvingsDesc

ornament = makeThing("ornament", ["trinket", "shiny trinket",
  "tribal ornament", "device"], strings.ornamentDesc, village)
ornament.descInRoom = strings.ornamentInRoom
ornament.fixed = true   // ("get all" doesn't try it)
ornament.canGet = function
	if not chief.argument then
		msg = strings.ornamentTooSoon
		if hans.location == village then msg += "  At least Hans was spared..."
		die msg
		return false
	end if
	self.moveTo null
	communicator.moveTo Player
	printWrap strings.ornamentTaken
	return false
end function

//----------------------------------------------------------------------
// The communicator and the transporter.  OPEN COMMUNICATOR, then say
// "Beam me up, Scotty" (12 points, once) and you're on the ship, in
// the transporter room (53).  Its platform (north) beams you back to
// where you were.  Or tell Scotty "beam me to the mountain" (5
// points, once), and you're on the Mountain Top (50), whose ice slide
// leads down to the hills.  Hans can't come, so he stays where you
// left him.  Scotty won't beam you out of a cave or a pit, or with one
// of Ugo's rocks.
//----------------------------------------------------------------------

Place.onShip = false
Place.underground = false   // (Scotty can't beam you out)
for room in [locker, corridor, transporterRoom]
	room.onShip = true
end for
for room in [pit, persontrap, gnomeShaft, cave, dragonsDen, magma, magmaWest]
	room.underground = true
end for

transporter = {}
transporter.returnTo = null   // where you beamed up from
transporter.lastTurn = -1     // the turn you last beamed (beam once a turn)

// Beam to dest, if you can.  Prints why not (Scotty's words), or msg.
transporter.beam = function(dest, msg)
	if Player.heavyLoad then
		printWrap strings.scottyTooHeavy
		return
	end if
	if Player.location.underground then
		printWrap strings.scottyNoLock
		return
	end if
	if dest == transporterRoom then self.returnTo = Player.location
	printWrap msg
	if hans.location == Player.location and dest == transporterRoom then
		printWrap "The last thing you see is Hans' jaw dropping."
	end if
	print
	self.lastTurn = state.turns
	Player.moveTo dest
	look
end function

// Does what was said ask to be beamed somewhere?  Returns "up",
// "down", "mountain", or null.
transporter.request = function(said)
	words = " " + plainWords(said) + " "
	asked = false
	for verb in ["beam", "energize", "transport", "send", "take", "put"]
		if words.indexOf(" " + verb + " ") != null then asked = true
	end for
	for place in ["mountain", "peak", "summit", "mountaintop", "snow", "snowy"]
		if words.indexOf(" " + place + " ") != null then return "mountain"
	end for
	if not asked then return null
	if words.indexOf(" up ") != null then return "up"
	for place in ["down", "back", "home", "ground", "planet"]
		if words.indexOf(" " + place + " ") != null then return "down"
	end for
	return null
end function

communicator = makeThing("communicator", ["device", "communications device",
  "ornament", "trinket"], strings.communicatorDesc, null)
communicator.isOpen = false
communicator.replies = [
  """Aye, sir?"" says the voice from the communicator.",
  """I cannae make ye out, sir,"" says the voice.  ""Are ye wantin' somethin'?""",
  """Just say the word, sir,"" says the voice, ""and I'll beam ye up."""]
communicator.describe = function
	super.describe
	if self.isOpen then printWrap "It's open." else printWrap "It's closed."
end function
communicator.handleCommand = function(cmd, pass)
	for verb in ["open", "flip open", "close", "shut"]
		if not self.matches(verb, cmd) then continue
		opening = (verb.indexOf("open") != null)
		if self.location != Player then
			printWrap "You aren't holding the communicator."
		else if self.isOpen == opening then
			printWrap "It's already " + "closed open".split[opening] + "."
		else if opening then
			self.isOpen = true
			printWrap strings.communicatorOpened
		else
			self.isOpen = false
			printWrap "Okay, the communicator is now closed."
		end if
		return true
	end for
	// "Scotty, beam me up" (that is, "tell scotty to beam me up"): he
	// isn't here, but he may be listening
	words = cmd.split
	if self.location == Player and scotty.location != Player.location and
	  words.len > 2 and ["tell", "ask"].indexOf(words[0]) != null and scotty.isCalled(words[1]) then
		order = words[2:].join
		if words[2] == "to" then order = words[3:].join
		if not self.isOpen and transporter.request(order) != "up" then
			printWrap "Nobody answers."
		else
			Player.converse "Scotty, " + order
		end if
		return true
	end if
	if self.matches(["talk to", "talk into", "speak to", "speak into", "use", "call"], cmd) then
		if self.isOpen then
			printWrap "Just say what you want.  Somebody's listening."
		else
			printWrap "You'd have to open it first."
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
communicator.hear = function(said)
	if transporter.lastTurn == state.turns then return
	if Player.location.onShip then
		// (in the transporter room, Scotty answers in person)
		if self.isOpen and Player.location != transporterRoom then
			req = transporter.request(said)
			if req == "up" then
				printWrap """Ye're already aboard, sir!"" says the voice."
			else if req != null then
				printWrap strings.scottyWrongRoom
			end if
		end if
		return
	end if
	req = transporter.request(said)
	if not self.isOpen then
		if req == "up" then printWrap "Nothing happens.  The communicator, being closed, keeps its own counsel."
		return
	end if
	if req == "up" then
		transporter.beam transporterRoom, strings.beamUp
		if Player.location == transporterRoom then
			scoring.awardOnce "beamUp", 12, "beaming up to the ship"
		end if
		return
	end if
	if req == "mountain" then
		printWrap strings.scottyFromGround
		return
	end if
	if scotty.namedIn(said) or not Player.charactersHere then
		reply = self.replies.pull
		self.replies.push reply
		printWrap reply
	end if
end function

// Scotty: a voice in the transporter room
scotty = makePerson("Scotty", ["scotty", "scottie", "voice", "scot",
  "scotsman", "engineer"], strings.scottyDesc, transporterRoom)
scotty.a = ""
scotty.descInRoom = null
scotty.canGet = function
	printWrap "He's only a voice."
	return false
end function
scotty.contain = function(obj)
	printWrap "There's nobody here to give it to, only a voice."
end function
scotty.dontKnow = function(topic)
	printWrap """Couldnae say, sir,"" says the voice."
end function
// What you say that asks for beaming isn't a topic: see listen.
// He also takes a bare "back down" or "home", which elsewhere isn't a request.
scotty.request = function(said)
	req = transporter.request(said)
	if req != null then return req
	home = false
	for w in plainWords(said).split
		if ["down", "back", "home", "ground", "planet"].indexOf(w) != null then
			home = true
		else if ["to", "me", "us", "please", "aye", "yes", "go", "sir", "scotty", "i",
		  "want", "just", "ok", "okay", "lets"].indexOf(w) == null then
			return null
		end if
	end for
	if home then return "down"
	return null
end function
scotty.topicIn = function(text)
	if self.request(text) != null then return null
	if self.asksElsewhere(text) and self.namesPlace(text) then return null
	return super.topicIn(text)
end function
scotty.talk = function(said=null)
	if said != null then return self.listen(said)
	printWrap """Aye, sir?"" says the voice.  ""Where to?"""
end function
scotty.hear = function(said)
	self.listen said
end function
// Does what was said name a place he can't send you, or ask to go
// somewhere?
scotty.farPlaces = ["volcano", "sun", "moon", "space", "fissure", "dragon", "den", "engine",
  "bridge", "castle", "palace", "reactor", "fission", "wizard", "town", "tavern", "jungle",
  "village", "hotel", "cave", "stars", "somewhere", "elsewhere"]
scotty.namesPlace = function(said)
	for w in plainWords(said).split
		if self.farPlaces.indexOf(w) != null then return true
	end for
	return false
end function
scotty.asksElsewhere = function(said)
	for w in plainWords(said).split
		if ["beam", "energize", "transport", "send", "take", "put", "go", "to", "where",
		  "drop"].indexOf(w) != null then return true
	end for
	return self.namesPlace(said)
end function
scotty.listen = function(said)
	if transporter.lastTurn == state.turns then return
	req = self.request(said)
	if req == "mountain" then
		transporter.beam mountainTop, strings.beamToMountain
		if Player.location == mountainTop then
			scoring.awardOnce "mountain", 5, "beaming down to the mountain"
		end if
	else if req == "down" then
		transporter.beam transporter.returnTo, """Aye, sir.""  " + strings.beamUp
	else if req == "up" then
		printWrap """Ye're already aboard, sir!"" says the voice."
	else if self.asksElsewhere(said) then
		printWrap strings.scottyCannaeReach
	else
		printWrap """Where to, sir?"" says the voice.  ""Back down, or somewhere else?"""
	end if
end function
scotty.order = function(order)
	self.listen order
end function
scotty.addSpeech ["mountain", "peak", "snowy peak", "summit", "snow", "mountain top"],
  """That snowy peak?"" says the voice.  ""I could put ye down on top of it, sir, if ye asked."""
scotty.addSpeech ["security", "alert", "footsteps", "guards"],
  """Dinnae mind the alert, sir,"" says the voice.  ""Security's been on its way since Tuesday."""
scotty.addSpeech ["ship", "spaceship", "starship", "locker", "suit", "box"],
  """She's a fine ship, sir,"" says the voice, ""but dinnae touch anythin'.  Except the locker; help yourself to that."""
scotty.addSpeech ["transporter", "platform", "beam", "beaming"],
  """Step onto the platform, sir, and I'll send ye back where ye came from,"" says the voice.  ""Or tell me where else ye'd like to go."""
scotty.addSpeech ["communicator", "ornament", "trinket", "device"],
  """Aye, that'd be the one we lost,"" says the voice.  ""Keep it, sir.  We've plenty."""
scotty.addSpeech ["scotland", "scottish", "haggis", "whisky", "bagpipes"],
  """Och, dinnae get me started,"" says the voice."

// The platform, north: back down to where you beamed up from
platform = Exit.oneWay(transporterRoom, "n", null)
platform.type = "platform"
platform.altNames = ["platform", "transporter platform", "transporter", "pad"]
platform.desc = "A round metal platform, quietly humming."
platform.invoke = function
	transporter.beam transporter.returnTo, strings.beamDown
end function

makeScenery "viewport", ["porthole", "window", "world", "view"],
  strings.viewportDesc, corridor, "It's part of the ship."
makeScenery "footsteps", ["bend", "security"], "You can hear them, but you can't see them.  You'd like to keep it that way.",
  corridor, "They're only sounds."

bend = Exit.oneWay(corridor, "s", null)
bend.altNames = ["bend", "corridor"]
bend.obvious = false
bend.failureMsg = "You'd rather not meet whoever owns those footsteps."

// The ice slide, down from the Mountain Top
exitOf(mountainTop, "down").altNames = ["slide", "ice slide"]
exitOf(mountainTop, "down").successMsg = "Whee!  You whiz down the ice slide, faster than you'd like, and land in a heap at the bottom."

// The ship's locker: an environment suit, and a metal box
suit = makeThing("suit", ["environment suit", "metallic suit",
  "metal suit", "helmet", "visor"], strings.suitDesc, locker)
suit.descInRoom = function
	if self.location == locker then return strings.suitInRoom
	return super.descInRoom
end function
suit.wearable = true
suit.size = 3
// It won't go on over the robe or the gauntlets, nor they over it.
suit.wear = function
	inWay = []
	for item in [robe, gauntlets]
		if item.worn then inWay.push item.name
	end for
	if inWay then
		printWrap "You're holding the suit, but it won't go on over the " + inWay.join(" and ") + ".  You'll have to take that off first.".replace("that", ["that", "those"][inWay.len > 1 or gauntlets.worn])
		return
	end if
	super.wear
end function
for item in [robe, gauntlets]
	item.wear = function
		if suit.worn then
			printWrap "You're holding the " + self.name + ", but " + ["it", "they"][self.plural] + " won't go on over the suit."
			return
		end if
		super.wear
	end function
end for
suit.handleCommand = function(cmd, pass)
	if self.worn then
		for name in ["visor", "helmet"]
			if match(["close", "shut", "lower", "put down", "pull down"], cmd) == name then
				state.it = name
				printWrap "It's down already, and sealed all round."
				return true
			else if match(["open", "raise", "lift", "get"], cmd) == name then
				state.it = name
				printWrap "It doesn't open.  It comes off with the rest of the suit, or not at all."
				return true
			end if
		end for
	else if self.matches(["close", "shut", "lower", "open", "raise"], cmd) then
		printWrap "You'd have to be wearing it."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
box = makeThing("box", ["metal box", "grey box", "gray box", "lunch box",
  "lunchbox"], strings.boxDesc, locker, Container)
box.capacity = 7
box.size = 3
box.handleCommand = function(cmd, pass)
	if self.matches(["open", "close", "shut"], cmd) then
		printWrap "It hasn't got a lid.  It's as open as it gets."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

//----------------------------------------------------------------------
// The umbrella flight and the volcano (47-49).  Walk into the gale near
// the palace (21) holding the open umbrella, or open it there, and the
// wind carries you off to the volcano (10 points); without the suit on,
// you fry.  Hans stays where he was.  The umbrella survives, battered.
// The volcano's ember burns: held bare, it kills you without the suit,
// and with the suit it burns what else you carry (not what you wear,
// nor the robe and gauntlets),
// one thing at a time; the ship's box carries it safely.  Down through the magma, west, west,
// and you climb out of the steaming fissure in the hills (42).
//----------------------------------------------------------------------

Thing.burns = false   // does the ember burn it?  (and has it, burnt)
Thing.burnt = false
for thing in [robe, gauntlets, sandwich, beer, umbrella, charm, brain,
  skin, vegOMatic, toothbrush]   // (and the note, below)
	thing.burns = true
end for
// ...but never your disguise, though it still can't share the box with it
Thing.spared = false
robe.spared = true
gauntlets.spared = true

umbrella.battered = false
umbrella.desc = function
	if self.battered then return strings.umbrellaBattered
	return strings.umbrellaDesc
end function

// Fly to the volcano, if you're holding the open umbrella in the gale.
// Return true if you flew (or died trying).
umbrellaFlight = function
	if umbrella.location != Player or not umbrella.isOpen then return false
	if gale.calm >= 2 then return false
	rock = Player.heavyLoad
	if rock then
		printWrap strings.flightTooHeavy.replace("ROCK", rock.name)
		return false
	end if
	printWrap strings.umbrellaFlight
	if hans.location == Player.location then printWrap strings.flightHansWaves
	print
	if not suit.worn then
		die strings.volcanoNoSuit
		return true
	end if
	printWrap strings.volcanoLanding
	umbrella.isOpen = false
	umbrella.battered = true
	state.lastExit = null   // (Hans stays behind)
	print
	Player.moveTo volcano
	look
	scoring.awardOnce "volcano", 10, "riding the gale to the volcano"
	return true
end function

// the two ways into the gale
for ex in [exitOf(grasslandsWind, "west"), exitOf(wizardsShack, "east")]
	ex.invoke = function
		if umbrellaFlight then return
		return super.invoke
	end function
end for

makeScenery "crater", ["walls", "wall", "cone", "rock", "chili",
  "meatball", "stove", "pot", "volcano"], strings.craterDesc, volcano,
  "It's all much too hot to handle, even for you."
makeScenery "magma", ["lava"], strings.craterDesc, volcano,
  "Not even with the suit's gloves on."
makeScenery "magma", ["lava", "molten rock", "rock"], strings.magmaDesc,
  magma, "It runs through your gloves like hot soup."
makeScenery "magma", ["lava", "molten rock", "rock"], strings.magmaWestDesc,
  magmaWest, "It runs through your gloves like warm soup."
makeScenery "fissure", ["crack", "steam", "fumes"], strings.fissureScenery,
  fissure, "You can't get steam.  Except in a metaphorical sense."
exitOf(magmaWest, "west").successMsg = strings.fissureClimb

ember = makeThing("ember", ["fiery ember", "firey ember", "glowing ember",
  "coal"], strings.emberDesc, volcano)
ember.descInRoom = function
	if self.location == volcano then return strings.emberInRoom
	return "There's a fiery ember here, glowing fiercely."
end function
ember.safeTurns = 0   // turns before it starts burning your things
ember.canGet = function
	if not suit.worn then
		printWrap strings.emberTooHot
		return false
	end if
	self.moveTo Player
	printWrap strings.emberGet
	self.safeTurns = 1
	return false
end function

// Straight into the box, from the floor: "put ember in box", "take ember
// with box"
ember.handleCommand = function(cmd, pass)
	if self.location == Player.location then
		for prep in ["in", "into", "inside", "with"]
			objs = matchPrep(["put", "get", "take", "pick up", "scoop", "scoop up", "catch"], prep, cmd)
			if not objs or not self.isCalled(objs[0]) or not refEquals(Player.findObj(objs[1], true), box) then continue
			state.it = self.name
			if suit.worn then box.contain self else printWrap strings.emberTooHot
			return true
		end for
	end if
	return super.handleCommand(cmd, pass)
end function

// Is the ember in your hands (or a pocket), not in the box?
ember.heldBare = function
	loc = self.location
	if loc == Player then return true
	return loc != null and loc != box and loc.location == Player
end function

// The box holds the ember safely, but nothing that burns along with it.
box.contain = function(obj)
	if obj == ember then
		for item in self.contents
			if item.burns then
				printWrap "Not with the " + item.name + " in there.  It would go up in flames."
				return
			end if
		end for
		obj.moveTo self
		printWrap strings.emberInBox
		return
	end if
	if obj.burns and ember.location == self then
		printWrap "In there with the ember?  The " + obj.name + " would go up in flames."
		return
	end if
	super.contain obj
end function

robe.contain = function(obj)
	if obj == ember then
		printWrap "Put a live ember in the pocket of an old robe?  No."
		return
	end if
	super.contain obj
end function

heat = {}
heat.hotRooms = [volcano, magma, magmaWest]
heat.tick = function
	if not suit.worn then
		if self.hotRooms.indexOf(Player.location) != null then
			die strings.heatKillsYou
		else if ember.heldBare then
			die strings.emberBurnsYou
		end if
		return
	end if
	if not ember.heldBare then return
	if ember.safeTurns > 0 then
		ember.safeTurns -= 1
		return
	end if
	if rnd < 0.5 then return
	burnable = []
	for item in Player.contents
		if item.burns and not item.spared and not item.worn then burnable.push item
	end for
	if not burnable then return
	item = burnable[floor(rnd * burnable.len)]
	for sub in item.contents[:]
		sub.moveTo Player
	end for
	item.moveTo null
	item.burnt = true
	printWrap "You notice your " + item.name + " burning to a crisp."
end function
addDaemon heat

//----------------------------------------------------------------------
// The Abominable Snowman, on the Mountain Top (50).  His heart froze
// when Yvette said he had all the charm of a glacier.  Give him the
// charm: now charming, he goes off to see her, and leaves you his Heart
// of Ice (15 points), which never melts.
//----------------------------------------------------------------------

snowman = makePerson("snowman", ["abominable snowman", "yeti",
  "abominable", "monster", "bigfoot", "fur"], strings.snowmanDesc, mountainTop)
snowman.introDesc = strings.snowmanIntro
snowman.descInRoom = function
	if not self.seen then return super.descInRoom
	return strings.snowmanInRoom
end function
snowman.canGet = function
	printWrap "He's eight feet tall and mostly muscle.  He'd get you first."
	return false
end function
snowman.talkMsgs = [
  "The snowman sighs, a long, frosty sigh that rattles the icicles.",
  """Go away,"" the snowman sniffs.  ""Can't you see I'm abominable?""",
  "The snowman stares at the next peak over, and sighs.",
  """Nobody loves a snowman,"" the snowman says.  ""Not after the first thaw."""]
snowman.dontKnow = function(topic)
	printWrap "The snowman just sighs, a long, frosty sigh, and doesn't answer."
end function
snowman.addSpeech ["heart", "ice", "frozen", "chest", "heart of ice"], strings.snowmanHeart
snowman.addSpeech ["yvette", "love", "she", "her", "girlfriend", "snowwoman",
  "lady", "woman", "polar bear", "next peak", "peak"], strings.snowmanYvette
snowman.addSpeech ["charm", "charming", "luck", "good luck"],
  """Charm?""  The snowman laughs hollowly.  ""I haven't got an ounce of it.  If I had, she'd never have left."""
snowman.addSpeech ["abominable", "yeti", "name", "snowman"],
  """Abominable is a strong word,"" says the snowman.  ""But it's what they all call me.  She did too, in the end."""
snowman.addSpeech ["ship", "sky", "orbit", "view"],
  """It goes round and round,"" says the snowman, ""like my thoughts of her."""
snowman.addSpeech ["slide", "ice slide", "down"],
  """It goes down to the hills,"" says the snowman.  ""Everything goes downhill, in the end."""
snowman.addSpeech ["baroness", "waiting"],
  """Waiting?""  The snowman nods slowly.  ""I know all about waiting."""
snowman.contain = function(obj)
	if obj == charm then
		charm.moveTo null
		heartOfIce.moveTo Player
		heartOfIce.salient = true
		self.moveTo null
		printWrap strings.snowmanGetsCharm
		scoring.awardOnce "heart", 15, "winning the Heart of Ice"
	else if obj == ember or obj == box and ember.location == box then
		printWrap "The snowman scrambles back through the snow.  ""Are you trying to kill me?"""
	else
		printWrap "The snowman looks at the " + obj.name + " and sighs.  ""That's nice,"" he says, and hands it back.  ""But it won't make her love me."""
	end if
end function

heartOfIce = makeThing("Heart of Ice", ["heart", "ice", "frozen heart",
  "heart of ice"], strings.heartDesc, mountainTop)
heartOfIce.a = "the"
heartOfIce.salient = false   // (in the snowman's chest)
heartOfIce.inChest = function
	return self.location == mountainTop and snowman.location == mountainTop
end function
heartOfIce.desc = function
	if self.inChest then return "Through a gap in the snowman's fur, you can see his heart: a lump of solid ice, which clinks when he sighs."
	return strings.heartDesc
end function
heartOfIce.canGet = function
	if self.inChest then
		printWrap strings.heartInChest
		return false
	end if
	return super.canGet
end function

//----------------------------------------------------------------------
// The West Wind.  At the Edge of World (17), a corked bottle is wedged
// in the grid below the edge, just out of reach: hook it with the
// umbrella's crook handle (GET BOTTLE WITH UMBRELLA, HOOK BOTTLE, USE
// UMBRELLA ON BOTTLE).  Uncork it and take out the message stuck in
// its neck.  Uncork the empty bottle in the gale (21) and it fills;
// cork it to keep the West Wind (12 points).  Left open anywhere else,
// the wind escapes.
//----------------------------------------------------------------------

bottle = makeThing("bottle", ["quart bottle", "green bottle", "glass bottle",
  "corked bottle", "cork", "neck"], strings.bottleDesc, edgeOfWorld, Container)
bottle.wedged = true
bottle.fixed = true    // ("get all" skips it while it's wedged)
bottle.corked = true
bottle.size = 2
bottle.descInRoom = function
	if self.wedged then return strings.bottleWedged
	return super.descInRoom
end function
bottle.desc = function
	s = strings.bottleDesc
	if self.corked then s += "  The cork is in tight." else s += "  It's uncorked."
	return s
end function

bottle.canGet = function
	if self.wedged then
		printWrap strings.bottleOutOfReach
		return false
	end if
	return super.canGet
end function

// Hook the bottle out of the grid with tool.
bottle.hookWith = function(tool)
	if not self.wedged then
		printWrap "The bottle's not stuck anywhere now."
	else if tool == null then
		printWrap "You've nothing with a hook on it."
	else if tool != umbrella then
		printWrap "The " + tool.name + " doesn't reach, and has no hook on the end."
	else
		if umbrella.isOpen then
			printAside "(closing the umbrella first)"
			umbrella.isOpen = false
		end if
		printWrap strings.bottleHooked
		self.wedged = false
		self.fixed = false
		self.moveTo Player
	end if
end function
bottle.useWith = function(tool)
	if tool != umbrella or not self.wedged then return false
	self.hookWith tool
	return true
end function

// The room the bottle is in (through whatever holds it)
bottle.room = function
	loc = self.location
	while loc != null and not (loc isa Room)
		loc = loc.location
	end while
	return loc
end function

bottle.uncork = function
	if self.wedged then return self.canGet
	if not self.corked then
		printWrap "It's already uncorked."
		return
	end if
	self.corked = false
	printWrap "You pull out the cork with a satisfying pop."
	if westWind.location == self then
		if self.room == grasslandsNearPalace and gale.calm < 2 then
			printWrap "The wind in the bottle whistles a greeting to the gale."
			return
		end if
		westWind.moveTo null
		printWrap strings.bottleWindOut
		return
	end if
	if self.room == grasslandsNearPalace then
		if gale.calm >= 2 then
			printWrap strings.bottleCalm
		else if message.location == self then
			printWrap strings.bottleMessageStuck
		else
			westWind.moveTo self
			printWrap strings.bottleFills
		end if
	else if [grasslandsBreeze, grasslandsWind].indexOf(self.room) != null and message.location != self then
		printWrap strings.bottleBreeze
	end if
end function

bottle.cork = function
	if self.wedged then return self.canGet
	if self.corked then
		printWrap "It's already corked."
		return
	end if
	self.corked = true
	if westWind.location == self then
		printWrap "You jam the cork in tight, with the wind inside.  The bottle hums faintly, and tugs westward."
		scoring.awardOnce "westWind", 12, "bottling the West Wind"
	else
		printWrap "You push the cork back in."
	end if
end function

bottle.handleCommand = function(cmd, pass)
	objs = matchPrep(["get", "take", "pick up", "hook", "reach", "fish",
	  "fish for", "grab"], "with", cmd)
	if objs and self.isCalled(objs[0]) and self.wedged then
		tool = Player.findObj(objs[1], true)
		if tool and not Player.has(tool) then tool = null
		if not tool then
			printWrap "You don't have any " + objs[1] + "."
		else
			self.hookWith tool
		end if
		state.it = self.name
		return true
	end if
	if self.matches(["hook", "fish", "fish for"], cmd) then
		tool = null
		if Player.has(umbrella) then tool = umbrella
		self.hookWith tool
		return true
	end if
	if self.matches(["uncork", "open", "unstopper"], cmd) or cmd == "pull cork" or
	  cmd == "remove cork" or cmd == "pull out cork" then
		self.uncork
		return true
	end if
	if self.matches("fill", cmd) or matchPrep("fill", "with", cmd) and self.isCalled(matchPrep("fill", "with", cmd)[0]) then
		if self.wedged then return self.canGet or true
		if self.corked then
			printWrap "You'd have to uncork it first."
		else if westWind.location == self then
			printWrap "It's already full of wind."
		else if self.room == grasslandsNearPalace and gale.calm >= 2 then
			printWrap strings.bottleCalm
		else if self.room == grasslandsNearPalace then
			printWrap strings.bottleMessageStuck
		else
			printWrap "With what?  There's nothing here worth bottling."
		end if
		return true
	end if
	if self.matches(["cork", "close", "shut", "stopper", "recork"], cmd) or
	  cmd == "put cork in bottle" or cmd == "replace cork" then
		self.cork
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

bottle.contain = function(obj)
	if obj == message and not self.corked and westWind.location != self then
		obj.moveTo self
		printWrap "You poke the message back into the neck of the bottle."
	else if obj == message and self.corked then
		printWrap "The bottle's corked."
	else
		printWrap "That won't go through the neck of the bottle."
	end if
end function

// Left open in the gale, an empty bottle fills; left open away from
// it, the wind goes home.
bottle.tick = function
	if self.corked or self.wedged then return
	room = self.room
	inGale = (room == grasslandsNearPalace and gale.calm < 2)
	if westWind.location == self then
		if inGale then return
		westWind.moveTo null
		if room == Player.location then printWrap strings.bottleWindEscapes
	else if inGale and message.location != self then
		westWind.moveTo self
		if room == Player.location then printWrap strings.bottleFills
	end if
end function
addDaemon bottle

message = makeThing("message", ["scroll", "letter", "rolled paper",
  "rolled-up message", "scrap"], strings.messageDesc, bottle)
message.handleCommand = function(cmd, pass)
	if self.matches("read", cmd) then
		if self.location == bottle then
			printWrap "It's rolled up inside the bottle.  You'll have to get it out first."
		else
			self.describe
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
message.canGet = function
	if self.location != bottle then return super.canGet
	if bottle.wedged then return bottle.canGet
	if bottle.corked then
		printWrap "You'd have to uncork the bottle first."
		return false
	end if
	self.moveTo Player
	printWrap "You fish the message out of the neck of the bottle."
	return false
end function

westWind = makeThing("West Wind", ["west wind", "westerly", "wind in bottle"],
  strings.westWindDesc, null)
westWind.a = "the"
westWind.size = 0
westWind.canGet = function
	printWrap "It's in the bottle.  That's rather the point."
	return false
end function

edgeDrop = Exit.oneWay(edgeOfWorld, "d", null)
edgeDrop.altNames = ["edge", "blackness", "grid"]
edgeDrop.obvious = false
edgeDrop.failureMsg = strings.edgeLookDown

//----------------------------------------------------------------------
// The Navel Lint.  East of the Jungle Path (33) is a persontrap (34):
// a ten-foot hole with no way out.  SEARCH the leaves for the vine,
// and THROW VINE (or LASSO ROOT) at the root up at the rim: it catches
// on the tenth try, every time (the misses come from a fixed list),
// and you climb out (8).  If Hans was with you, he sensed the trap and
// stayed at the rim: THROW VINE TO HANS and he pulls you out at once.
// Whatever you left down there comes up with you, and you never fall
// in again.  Back at 33, PUT VINE ACROSS SLOWSAND (or THROW VINE
// OVER it) bridges the slowsand (7), south to 35.  From the limb of
// the tree (37), DROP SANDWICH THROUGH HOLE: the dragon eats it and
// sleeps belly up.  Then JUMP THROUGH HOLE (or walk in from 36) and
// GET LINT (15).  Meet the dragon awake, and it eats you.
//----------------------------------------------------------------------

// Commands like "throw X at Y": [X, Y] (Y is null for a plain "throw
// X" or "throw X up"), or null if cmd doesn't start with one of verbs.
throwParse = function(cmd, verbs)
	words = cmd.split
	if verbs.indexOf(words[0]) == null or words.len < 2 then return null
	rest = words[1:].join
	for prep in [" at ", " to ", " over ", " across ", " around ",
	  " onto ", " on ", " toward ", " towards ", " into ", " in ",
	  " through ", " down ", " up "]
		i = rest.indexOf(prep)
		if i == null then continue
		return [trimTail(rest[:i]), rest[i + prep.len:]]
	end for
	return [trimTail(rest), null]
end function
trimTail = function(s)
	for tail in [" up", " down", " out", " upward", " upwards"]
		if s.len > tail.len and s[-tail.len:] == tail then return s[:-tail.len]
	end for
	return s
end function
throwVerbs = ["throw", "toss", "fling", "cast", "hurl", "swing"]

// The persontrap
trapWay = Exit.oneWay(thickJungle, "e", persontrap)
trapWay.successMsg = "You take one step east, and the ground gives way beneath your feet!"
trapWay.escaped = false
thickJungle.desc = function
	if vine.bridging then return strings.thickJungleDescBridged
	if trapWay.escaped then return strings.thickJungleDescAfter
	return strings.thickJungleDesc
end function
persontrap.desc = function
	s = strings.persontrapDesc
	if hans.location == thickJungle then s += "  Hans is peering down at you from the rim."
	return s
end function

leaves = makeScenery("leaves", ["leaf", "floor", "ground", "litter", "debris", "dead leaves"],
  "A carpet of dead leaves, ankle deep, and whatever's under them.",
  persontrap, "You pick up a handful of leaves, look at them, and drop them again.")
makeScenery "walls", ["wall", "clay", "sides", "hole", "persontrap", "trap", "rim"],
  "The walls are slick clay, ten feet high, without a handhold anywhere.",
  persontrap, "The clay comes off in your hands.  Nothing useful comes with it."
root = makeScenery("root", ["gnarled root", "roots"], strings.rootDesc,
  persontrap, "It's ten feet up.  You're not.")
root.useWith = function(tool)
	if not refEquals(tool, vine) then return false
	vine.throwAt "root"
	return true
end function

// No way out but the vine
persontrap.handleCommand = function(cmd, pass)
	words = cmd.split
	p = throwParse(cmd, throwVerbs)
	if p and p[1] and hans.isCalled(p[1]) and hans.location == thickJungle and not vine.isCalled(p[0]) then
		obj = Player.findObj(p[0], true)
		if obj == null or not Player.has(obj) then
			printWrap "You don't have any " + p[0] + "."
		else
			state.it = obj.name
			printWrap strings.hansTooShort.replace("THING", obj.name)
		end if
		return true
	end if
	if hans.location == thickJungle and (["shout", "yell", "call", "holler",
	  "scream"].indexOf(words[0]) != null or (["tell", "ask", "talk"].indexOf(words[0]) != null and
	  words.indexOf("hans") != null) or words[0] == "hans") then
		printWrap """Ja, I am here!"" Hans calls down.  ""Trow me ze end of somesing, und I pull you out!"""
		return true
	end if
	if directions.indexOf(cmd) != null or ["go", "climb", "exit", "leave",
	  "escape", "jump"].indexOf(words[0]) != null or cmd == "get out" then
		if vine.caught then
			vine.climbOut
		else
			printWrap strings.trapClimb
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The vine: a lasso in the persontrap, then the bridge over the slowsand
vine = makeThing("vine", ["length of vine", "rope", "lasso", "creeper", "liana"],
  strings.vineDesc, null)
vine.a = "a length of"
vine.tries = 0          // throws at the root so far
vine.caught = false     // caught on the root, ready to climb
vine.bridging = false   // across the slowsand
leaves.hide vine
vine.canGet = function
	if not self.bridging then return true
	printWrap "It's tied fast, and it's your only way across the slowsand."
	return false
end function

vine.handleCommand = function(cmd, pass)
	words = cmd.split
	target = null
	p = throwParse(cmd, throwVerbs)
	if p and self.isCalled(p[0]) then
		self.throwAt p[1]
		return true
	end if
	if words[0] == "lasso" and words.len > 1 then
		rest = words[1:].join.split(" with ")
		if rest.len == 1 or self.isCalled(rest[1]) then
			self.throwAt rest[0]
			return true
		end if
	end if
	if Player.location == thickJungle then
		for verb in ["put", "lay", "place", "stretch", "tie", "use"]
			for prep in ["across", "over", "on", "to"]
				objs = matchPrep(verb, prep, cmd)
				if objs and self.isCalled(objs[0]) and bridgeTarget(objs[1]) then
					self.throwAt objs[1]
					return true
				end if
			end for
		end for
		if (["make", "build"].indexOf(words[0]) != null and words.indexOf("bridge") != null) or cmd == "bridge" then
			self.throwAt "slowsand"
			return true
		end if
		objs = matchPrep("bridge", "with", cmd)
		if (objs and self.isCalled(objs[1])) or (words[0] == "bridge" and slowsand.isCalled(words[1:].join)) then
			self.throwAt "slowsand"
			return true
		end if
	end if
	if Player.location == persontrap then
		if matchPrep("tie", "to", cmd) and self.isCalled(matchPrep("tie", "to", cmd)[0]) then
			printWrap "You'd have to get up there to tie it to anything.  Try throwing it."
			return true
		end if
		if self.matches(["climb", "climb up"], cmd) then
			if self.caught then
				self.climbOut
			else
				printWrap "Climbing a vine works much better when the other end is tied to something."
			end if
			return true
		end if
	end if
	return super.handleCommand(cmd, pass)
end function

// Something at 33 you could bridge the slowsand with the vine by
// throwing it at (or putting it across)
bridgeTarget = function(target)
	return slowsand.isCalled(target) or ["other side", "far side", "tree",
	  "trees", "fern", "ferns", "far tree", "it"].indexOf(target) != null
end function

// Throw the vine at target (or at nothing in particular, if null)
vine.throwAt = function(target)
	if self.bridging then
		printWrap "It's tied fast across the slowsand."
		return
	end if
	if not Player.has(self) then
		printAside "(first picking up the vine)"
		self.moveTo Player
	end if
	if Player.location == persontrap then
		if target and hans.isCalled(target) then
			if hans.location == thickJungle then
				self.hansPull
			else
				printWrap "Hans isn't up there to catch it.  Nobody is."
			end if
		else
			self.lassoRoot
		end if
	else if Player.location == thickJungle and (target == null or bridgeTarget(target)) then
		self.bridge
	else
		printWrap "You twirl the vine over your head like a cowboy, then feel silly and stop."
	end if
end function

vine.lassoRoot = function
	if self.caught then
		printWrap "It's already caught on the root."
		self.climbOut
		return
	end if
	self.tries += 1
	if self.tries < 10 then
		printWrap strings["vineMiss" + self.tries]
		return
	end if
	self.caught = true
	printWrap strings.vineCatches
	self.climbOut
end function

// Hans hauls you out, first time
vine.hansPull = function
	rock = Player.heavyLoad
	if rock then
		printWrap "Hans takes one look at the " + rock.name + ".  ""Ach, nein.  You I pull out.  Ze rock, no."""
		return
	end if
	printWrap strings.hansPullsYouOut
	self.escape
end function

vine.climbOut = function
	rock = Player.heavyLoad
	if rock then
		printWrap "You can't climb a vine with the " + rock.name + " in your arms."
		return
	end if
	printWrap "Hand over hand, you haul yourself up the vine and over the rim."
	self.escape
end function

// Out of the persontrap, with the vine and whatever you left down there
vine.escape = function
	self.caught = false
	self.moveTo Player
	left = []
	for item in persontrap.contents[:]
		if item isa Exit or not item.salient or item isa Character or
		  refEquals(item, Player) then continue
		left.push item
		item.moveTo thickJungle
	end for
	if left then
		names = []
		for item in left
			names.push item.fullName
		end for
		printWrap "Then you haul up what you left below, on the end of the vine: " + names.join(", ") + "."
	end if
	trapWay.escaped = true
	trapWay.dest = null
	trapWay.failureMsg = "The only thing east is the persontrap, and you've seen quite enough of it."
	persontrapHole.moveTo thickJungle
	print
	scoring.awardOnce "persontrap", 8, "climbing out of the persontrap"
	print
	state.lastExit = null
	Player.moveTo thickJungle
	look
	if hans.location == thickJungle then
		printWrap "Hans claps you on the back.  ""I knew you could do it!  Eventually."""
	end if
end function

// The slowsand, and the bridge
slowsand = makeScenery("slowsand", ["sand", "pit", "slowsand pit", "pit of slowsand",
  "quicksand", "bog"], strings.slowsandDesc, thickJungle,
  "You get a handful of it, eventually.  It isn't worth the wait.")
slowsand.contain = function(obj)
	printWrap "It would take the " + obj.name + ", given time, and it wouldn't give " + ["it", "them"][obj.plural] + " back."
end function
slowsand.useWith = function(tool)
	if not refEquals(tool, vine) then return false
	vine.throwAt "slowsand"
	return true
end function
persontrapHole = makeScenery("persontrap", ["hole", "trap", "mantrap"],
  "It's a hole ten feet deep, cleverly hidden under leaves.  You know that now.",
  null, "It's a hole.  You can't pick up a hole.")
bridgeWay = Exit.oneWay(thickJungle, "s", null)
bridgeWay.obvious = false
bridgeWay.failureMsg = strings.slowsandWade
bridgeWay.steepMsg = "Across that wobbly vine with the ROCK?  You'd both end up in the slowsand."
vine.bridge = function
	printWrap strings.vineBridge
	self.bridging = true
	self.fixed = true
	self.salient = false   // (the room text has it)
	self.moveTo thickJungle
	bridgeWay.dest = flowerPath
	bridgeWay.obvious = true
	print
	scoring.awardOnce "bridge", 7, "bridging the slowsand"
end function
makeScenery "vine bridge", ["vine", "bridge", "slowsand", "sand", "pit"],
  "Your vine, stretched tight across the slowsand.  It sags in the middle, but it holds.",
  flowerPath, "It's tied fast, and it's your only way back across the slowsand."

// Climbing the tree
treeBase.handleCommand = function(cmd, pass)
	if ["climb", "climb tree", "climb up", "climb up tree", "climb bark"].indexOf(cmd) != null then
		exitOf(self, "up").invoke
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// The hole, from the tree
inTree.desc = function
	if dragon.coma then return strings.inTreeDescComa
	return strings.inTreeDesc
end function
treeHole = makeScenery("hole", ["den", "another hole"], "", inTree,
  "It's a hole.  You can't pick up a hole.")
treeHole.desc = function
	if dragon.coma then return "Through the hole you can see the dragon, flat on its back and snoring."
	return "Through the hole you can see the dragon, snoozing lightly, ten feet below.  That's a short way down, and an even shorter way into its mouth."
end function
treeDragon = makeScenery("dragon", ["green dragon", "beast", "monster"], "", inTree,
  "From up here?  From anywhere?")
treeDragon.desc = function
	if dragon.coma then return dragon.desc
	return strings.dragonFromTree
end function
treeHole.contain = function(obj)
	dropThroughHole obj
end function
treeDragon.contain = @treeHole.contain

inTree.handleCommand = function(cmd, pass)
	words = cmd.split
	if words.len > 2 and words[1] == "through" and ["drop", "push", "put", "dump", "lower", "throw", "toss"].indexOf(words[0]) != null then
		printWrap words[0][0].upper + words[0][1:] + " what through the hole?"
		return true
	end if
	p = throwParse(cmd, throwVerbs + ["drop", "push", "put", "dump", "lower", "give"])
	if p and ((p[1] and (treeHole.isCalled(p[1]) or treeDragon.isCalled(p[1]))) or
	  (p[1] == null and throwVerbs.indexOf(words[0]) != null)) then
		obj = Player.findObj(p[0], true)
		if obj == null then
			printWrap "You don't have any " + p[0] + "."
		else
			state.it = obj.name
			dropThroughHole obj
		end if
		return true
	end if
	if words[0] == "feed" then
		if not Player.has(sandwich) then
			printWrap "You have nothing it would want to eat.  Except you."
		else
			dropThroughHole sandwich
		end if
		return true
	end if
	if (words.len == 1 and ["jump", "dive", "leap"].indexOf(cmd) != null) or
	  (["jump", "dive", "leap", "enter", "go", "climb"].indexOf(words[0]) != null and
	  words.len > 1 and (treeHole.isCalled(words[-1]) or words[-1] == "dragon")) then
		jumpIntoDen
		return true
	end if
	if cmd == "climb down" or cmd == "climb down tree" then
		exitOf(self, "down").invoke
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

dropThroughHole = function(obj)
	if not Player.has(obj) then
		printWrap "You aren't holding " + obj.fullName + "."
		return
	end if
	if obj.worn then
		printWrap "You'd have to take it off first."
		return
	end if
	if refEquals(obj, sandwich) and not dragon.coma then
		obj.moveTo null
		dragon.coma = true
		lint.moveTo dragonsDen
		printWrap strings.dragonEatsSandwich
		return
	end if
	obj.moveTo dragonsDen
	if dragon.coma then
		printWrap "The " + obj.name + " drops through the hole and bounces off the dragon's belly."
	else
		printWrap "The " + obj.name + " drops through the hole and lands by the dragon's nose.  It opens one eye, sniffs, and shuts it again.  Evidently the " + obj.name + " isn't edible."
	end if
end function

jumpIntoDen = function
	printWrap "You take a deep breath you don't strictly need, and jump."
	print
	withHans = hans.following and hans.location == inTree and dragon.coma
	state.lastExit = null
	Player.moveTo dragonsDen
	look
	if withHans then
		hans.moveTo dragonsDen
		printWrap "Hans lands beside you with a whump and a ""Hoopla!"""
	end if
end function

// The dragon
dragon = makePerson("dragon", ["green dragon", "beast", "monster", "belly",
  "tummy", "stomach", "navel", "belly button"], "", dragonsDen)
dragon.coma = false   // (it ate the sandwich)
dragon.desc = function
	if self.coma and lint.location != dragonsDen then return strings.dragonComaDescPlucked
	if self.coma then return strings.dragonComaDesc
	return strings.dragonIntro
end function
dragon.descInRoom = function
	if self.coma and lint.location != dragonsDen then return strings.dragonComaInRoomPlucked
	if self.coma then return strings.dragonComaInRoom
	return strings.dragonIntro
end function
dragon.canGet = function
	printWrap "It must weigh as much as a house.  A large house, with a dragon in it."
	return false
end function
dragon.talk = function(said=null)
	printWrap "The dragon only snores.  Somewhere in there is a contented ""mmmf."""
end function
dragon.dontKnow = function(topic)
	self.talk
end function
dragon.contain = function(obj)
	printWrap "It's had quite enough, thanks."
end function
dragon.handleCommand = function(cmd, pass)
	if self.matches(["tickle", "pet", "pat", "scratch", "rub"], cmd) then
		printWrap "The dragon giggles in its sleep, and a puff of smoke drifts from its nostrils."
		return true
	end if
	if self.matches(["wake", "wake up", "kick", "hit", "attack", "kill", "poke", "punch", "fight", "slay"], cmd) then
		printWrap "Let sleeping dragons lie.  Especially this one."
		return true
	end if
	if self.matches("feed", cmd) then
		self.contain null
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
dragon.tick = function
	if Player.location == dragonsDen and not self.coma then die strings.dragonEatsYou
end function
addDaemon dragon

lint = makeThing("navel lint", ["lint", "wad", "wad of lint", "fluff", "fuzz",
  "dragon lint", "belly button lint"], strings.lintDesc, null)
lint.a = "some"
lint.salient = false   // (the dragon's description has it, at first)
lint.canGet = function
	if self.location != dragonsDen then return true
	self.salient = true
	self.moveTo Player
	printWrap strings.lintGet
	print
	scoring.awardOnce "lint", 15, "getting the navel lint"
	return false
end function
lint.handleCommand = function(cmd, pass)
	for verb in ["get", "take", "pick", "pull", "pluck", "remove", "extract"]
		objs = matchPrep(verb, "from", cmd)
		if objs and self.isCalled(objs[0]) and self.location == dragonsDen then
			self.canGet
			return true
		end if
	end for
	if self.matches(["pick", "pluck", "pull", "pull out", "extract"], cmd) then
		if self.location == dragonsDen then self.canGet else printWrap "You already have it."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

//----------------------------------------------------------------------
// The gnomes.  Two guards at the Cave Entrance (45) let nobody in, but
// can't resist a gadget: give them the Veg-O-Matic and they play with
// it for two turns (the turn you give it and the next), then pocket it
// and go back to their posts.  Inside, in the Gnome Shaft (46), Gnolan
// is too busy for you until you mention the wizard; then he studies
// your bones (once you take off the robe) and regrows your flesh.
//----------------------------------------------------------------------

captain = makePerson("captain", ["gnome captain", "guard captain",
  "guards", "gnome guards", "gun", "badge"], strings.captainDesc, caveEntrance)
captain.busy = 0   // turns into playing with the gadget (0: on guard)
captain.vouched = false   // you've told him the wizard sent you, having paid
gnomeGuard = makePerson("gnome guard", ["gnome", "guard", "second gnome",
  "second guard", "other guard", "other gnome"], strings.gnomeGuardDesc, caveEntrance)

guardsContain = function(obj)
	if not refEquals(obj, vegOMatic) then
		printWrap "The guard looks at the " + obj.name + " with a very bored expression, and politely declines to accept."
		return
	end if
	obj.moveTo captain
	obj.price = null   // (or he'd sell it back)
	captain.busy = 1
	printWrap strings.guardsGetGadget
end function
captain.contain = @guardsContain
gnomeGuard.contain = @guardsContain

guardsTalk = function(said=null)
	if captain.busy then
		printWrap "The guards don't even look up from the Veg-O-Matic."
	else if gnolan.expecting then
		printWrap strings.guardsTalkExpecting
	else if captain.letsYouIn then
		printWrap """Go on in,"" says the captain.  ""Mustn't keep a wizard waiting."""
	else if vegOMatic.location == captain and gnolan.doneWorking then
		printWrap """Thanks again for the gadget,"" says the captain.  ""Can't let you back in, mind.  Orders."""
	else if vegOMatic.location == captain then
		printWrap strings.guardsTalkPaid
	else
		printWrap strings.guardsTalk
	end if
end function
captain.talk = @guardsTalk
gnomeGuard.talk = @guardsTalk

// You've missed your chance to slip in while they played, but you did pay:
// so once the wizard has sent you to Gnolan, say so, and they let you in.
captain.letsYouIn = function
	return self.vouched and gnolan.treatment == 0
end function

for g in [captain, gnomeGuard]
	g.addSpeech ["gnolan", "wizard", "flesh"], function
		if gnolan.expecting then return strings.guardsTalkExpecting
		if vegOMatic.location == captain and (captain.busy or captain.letsYouIn) then
			guardsTalk
			return ""
		end if
		if vegOMatic.location == captain and goals.knows("gnolan") and gnolan.treatment == 0 then
			captain.vouched = true
			return strings.guardsVouched
		end if
		if vegOMatic.location == captain and gnolan.treatment == 0 then return strings.guardsNotSent
		return """Gnolan's busy,"" says the captain.  ""Gnolan's always busy.  Nobody goes in."""
	end function
	g.addSpeech ["cave", "shaft", "permission", "orders", "visitor", "visitors", "enter"], function
		guardsTalk
		return ""
	end function
	g.addSpeech ["machinery", "machine", "sound", "noise", "gadget", "gadgets", "contraption", "veg-o-matic", "vegomatic"], function
		if vegOMatic.location == captain then
			guardsTalk
			return ""
		end if
		return "The guards' eyes go a little misty.  ""We're not supposed to accept gifts,"" the captain says, in the tone of one who hopes very much to be offered one."
	end function
	g.addSpeech ["gun", "guns"],
	  """It's a disintegrator,"" says the captain proudly.  ""Or a can opener.  Depends which end."""
end for

captain.descInRoom = function
	if not self.seen then
		self.seen = true
		return self.desc
	end if
	if self.busy then return "The gnome guards are huddled over the Veg-O-Matic, babbling excitedly."
	return "The gnome captain stands guard at the cave mouth."
end function
gnomeGuard.descInRoom = function
	if not self.seen then
		self.seen = true
		return self.desc
	end if
	if captain.busy then return null
	return "The other gnome guard puffs out his chest at you."
end function

captain.tick = function
	if not self.busy then return
	self.busy += 1
	if self.busy < 3 then return
	self.busy = 0
	if Player.location == caveEntrance then
		printWrap "The gnomes pocket the device and they return to their posts."
	end if
end function
addDaemon captain

shaftWay = Exit.oneWay(caveEntrance, "e", gnomeShaft)
shaftWay.altNames = ["cave", "shaft", "entrance", "cave mouth"]
shaftWay.invoke = function
	if gnolan.expecting and not captain.busy then
		printWrap strings.guardsExpecting
		print
		super.invoke
		return
	end if
	if captain.letsYouIn and not captain.busy then
		printWrap "The gnome guards step smartly aside."
		print
		scoring.awardOnce "gnomeGuards", 10, "getting past the gnome guards"
		super.invoke
		return
	end if
	if not captain.busy then
		printWrap "The gnome guards very politely beg you not to enter, lest they have to blow your head off."
		return
	end if
	printWrap "The gnome guards are so interested in their new gadget that they fail to notice as you enter the cave."
	print
	scoring.awardOnce "gnomeGuards", 10, "getting past the gnome guards"
	super.invoke
end function

// The gnomes of the shaft: a crowd, too busy to bother with you
gnomes = makePerson("gnomes", ["gnome", "little gnomes", "workers",
  "underlings"], strings.gnomesDesc, gnomeShaft)
gnomes.a = ""
gnomes.descInRoom = null
gnomes.isCalled = function(s)
	if s == "gnome" and gnolan.location == gnomeShaft then return false   // (you mean Gnolan)
	return super.isCalled(s)
end function
gnomes.dontKnow = function(topic)
	self.talk
end function
gnomes.talk = function(said=null)
	printWrap "The gnomes are far too busy to talk.  One hands you a wrench in passing, and another takes it back."
end function
gnomes.canGet = function
	printWrap "They scatter out of reach like startled chickens, then go straight back to work."
	return false
end function
gnomeMachines = makeScenery("contraptions", ["contraption", "machines", "machinery",
  "devices", "gadgets", "gauge", "gauges", "needle", "needles", "wheel", "wheels",
  "belt", "belts", "pipe", "pipes", "sparks"], strings.gnomeContraptions, gnomeShaft,
  "A gnome slaps your hand away.  ""Don't touch!  That one's live.""")
gnomeMachines.handleCommand = function(cmd, pass)
	if self.matches(["turn on", "turn off", "switch on", "switch off", "shut off", "shut down", "stop", "start"] + fiddleVerbs, cmd) then
		printWrap self.noGetMsg
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// Gnolan, the inventor.  treatment counts his work on you, as the
// original did: 0 not begun, 1-9 studying your bones (he waits while
// you're wearing anything over them), 10 done.
gnolan = makePerson("Gnolan", ["gnolan", "gnome", "inventor"],
  strings.gnolanDesc, null)
gnolan.a = ""
gnolan.seen = true      // he introduces himself when he hustles up
gnolan.treatment = 0
gnolan.expecting = false // sent you off for a brain; the guards will let you back in
gnolan.shooed = 0       // how many times he's told you he's busy
gnolan.doneWorking = function
	return self.treatment >= 10
end function

gnolan.descInRoom = function
	if self.treatment == 0 then return "Gnolan bustles about, looking very busy."
	if self.doneWorking then return "Gnolan is admiring his handiwork (you)."
	return "Gnolan is here, studying you."
end function

gnolan.talk = function(said=null)
	if self.expecting then
		self.startTreatment
	else if self.treatment == 0 then
		printWrap """Very busy today,"" says Gnolan, without stopping.  ""Come back tomorrow."""
	else if self.doneWorking then
		printWrap strings.gnolanAfter
	else
		printWrap """Hold still,"" says Gnolan.  ""I'm thinking."""
	end if
end function

gnolan.startTreatment = function
	if self.doneWorking then
		printWrap strings.gnolanAfter
		return
	else if self.treatment > 0 then
		printWrap """Yes, yes, the wizard,"" says Gnolan.  ""Hold still."""
		return
	else if not wizard.brainDone then
		goals.learn "brain"
		if self.expecting then printWrap strings.gnolanBrainFirst else printWrap strings.gnolanNoBrain
		self.expecting = true
		return
	end if
	if self.expecting then printWrap strings.gnolanBrainReady else printWrap strings.gnolanWizardSent
	self.expecting = false
	self.treatment = 1
end function
gnolan.addSpeech ["wizard", "wizards", "wizard sent me", "old man"], function
	gnolan.startTreatment
end function
gnolan.addSpeech ["flesh", "body", "bones", "help"], function
	if gnolan.expecting then
		gnolan.startTreatment
		return null
	end if
	if gnolan.treatment == 0 then return """Flesh?  No time, no time,"" says Gnolan.  ""Come back tomorrow."""
	if gnolan.doneWorking then return strings.gnolanAfter
	return """All in good time,"" says Gnolan, poking a rib."
end function

gnolan.addSpeech ["brain", "brains"], function
	if gnolan.expecting then
		gnolan.startTreatment
		return null
	end if
	if wizard.brainDone then return """A good one makes all the difference,"" says Gnolan.  ""You'd be surprised how many people put it off."""
	return strings.gnolanBrainsNotMine
end function
gnolan.addSpeech ["wire", "wires", "switch", "electrical device"], function
	if gnolan.doneWorking then return """Lovely, weren't they?"" says Gnolan.  ""You hardly smoked at all."""
	return strings.gnolanWires
end function
gnolan.addSpeech ["bucket", "big bucket", "paste"], strings.gnolanBucket
gnolan.addSpeech ["staff", "gizmo"], strings.gnolanStaff
gnolan.addSpeech ["contraption", "machine", "machinery", "gadget", "device", "gauge"], strings.gnolanMachines
gnolan.addSpeech ["veg-o-matic", "vegomatic"], strings.gnolanVegOMatic
gnolan.addSpeech ["palace", "tower"], strings.gnolanPalace
gnolan.addSpeech ["nilrem", "magician"], strings.gnolanNilrem
gnolan.addSpeech ["wind", "gale"], strings.gnolanWind
gnolan.contain = function(obj)
	if refEquals(obj, brain) then self.respondTo "brain" else super.contain obj
end function
gnolanStaff = makeThing("staff", ["gizmo", "metal staff", "whirling gizmo", "shiny gizmo"],
  "It's a plain metal staff, with a shiny gizmo on the end that whirls, for reasons of its own.", gnolan)
gnolanStaff.salient = false
gnolanStaff.refusal = """Ah-ah!"" says Gnolan, whisking it out of reach.  ""It isn't finished.  Nothing with a whirling part ever is."""
gnolan.addSpeech ["tomorrow", "today", "busy"],
  """Tomorrow's looking busy, too,"" Gnolan admits.  ""It generally is, by the time it gets here."""
gnolan.addSpeech ["work", "job", "gnome", "workers", "underling"],
  """Best crew in the mountain,"" says Gnolan.  ""Only crew in the mountain.  We've never found time to look into it."""
gnolan.addSpeech ["guard", "captain"],
  """Good lads,"" says Gnolan.  ""I'd let them in to see the machines, but then who'd keep people out?"""

// Anything covering your bones gets in his way
gnolan.inTheWay = function
	for thing in [suit, robe, skin, gauntlets]
		if thing.worn then return thing
	end for
	return null
end function

gnolan.tick = function
	if Player.location != gnomeShaft then return
	if self.treatment == 0 then
		if self.location != gnomeShaft then
			self.moveTo gnomeShaft
			printWrap strings.gnolanShoos
		else if self.expecting then
			// back with a brain: he gets straight to work
			if wizard.brainDone then self.startTreatment
		else
			self.shooed += 1
			if self.shooed % 3 == 0 then printWrap "Gnolan bustles past again.  ""Still here?  Very busy today.  Come back tomorrow."""
		end if
		return
	end if
	if self.doneWorking then return
	cover = self.inTheWay
	if cover == robe then
		printWrap """Please disrobe, so I may study your bones for a moment."""
		return
	else if cover then
		printWrap """Please take off the " + cover.name + ", so I may study your bones for a moment."""
		return
	end if
	self.treatment += 1
	if self.treatment == 2 then
		printWrap "Gnolan asks that you permit him to study your bones for a moment."
	else if self.treatment == 3 then
		printWrap "Gnolan begins poking at your bones with a finger, and making notes on a pad."
	else if self.treatment < 10 then
		printWrap strings["gnolanStudies" + (self.treatment - 3)]
	else
		printWrap "Finally, Gnolan sets to work.  " + strings.gnolanWorks
		printWrap strings.gnolanAfter
		scoring.awardOnce "flesh", 25, "getting your flesh back"
		wizardLeaves
	end if
end function
addDaemon gnolan

// Leaving the shaft: once Gnolan has begun, he won't let you go.  Before
// that it does no harm: the guards let you back in once you say the
// wizard sent you (see captain.vouched).
shaftExit = Exit.oneWay(gnomeShaft, "w", caveEntrance)
shaftExit.altNames = ["out", "cave mouth", "entrance"]
shaftExit.invoke = function
	if gnolan.treatment > 0 and not gnolan.doneWorking then
		printWrap "Gnolan catches you by the elbow.  ""Not yet, not yet!  I'm not finished with you."""
		return
	end if
	super.invoke
end function

// While Gnolan works, the wizard "goes fission" (and takes the demon
// with him), leaving a note in the shack.  Nilrem goes too, but only once
// you've heard his chant; see nilrem.tick.
wizardLeaves = function
	for who in [wizard, demon]
		who.moveTo null
	end for
	note.moveTo wizardsShack
	toad.moveTo wizardsShack
	for thing in [ingredients, books, statuette]
		thing.noGetMsg = "You'd better not.  The wizard may be gone, but wizards have a way of noticing."
	end for
	bookcase.noGetMsg = "It's full of books, and very heavy."
end function

// What holds the note down.  (Not a bottle: nothing in the shack should
// look as if it might hold the West Wind.)
toad = makeScenery("petrified toad", ["toad", "stone toad", "frog", "paperweight"],
  strings.toadDesc, null, "You'd better not.  The wizard may be gone, but wizards have a way of noticing.  So, possibly, do toads.")

note = makeThing("note", ["paper", "list", "recipe"],
  strings.noteText, null)
note.handleCommand = function(cmd, pass)
	if self.matches("read", cmd) then
		self.describe
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
note.describe = function
	goals.learn "note"
	super.describe
end function
note.underToad = true   // until you take it
note.descInRoom = function
	if self.underToad then return "A note lies in the middle of the floor, weighted down with a petrified toad."
	return "You see a note here."
end function
note.moveTo = function(newLoc)
	if newLoc == Player then self.underToad = false
	super.moveTo newLoc
end function
note.burns = true   // (see the ember)

// The skin fits only once your flesh is back; then it's yours for good.
skin.wearable = true
skin.wear = function
	if not gnolan.doneWorking then
		printWrap "The skin just sort of hangs loosely on your frame, and doesn't fit well at all.  After all, you're just skin and bones!"
		self.worn = true
		return
	end if
	printWrap "The skin stretches over your flesh snugly, and closes permanently without a seam!"
	self.moveTo null
	Player.hasSkin = true
end function
Player.hasSkin = false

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
// Desire.  Climb the fire escape (44 W) into the Happy Hotel's room
// (16).  The turn you arrive you hear footsteps and giggling in the
// hall; HIDE (under the bed) on the next turn, or the couple come in,
// see you in the mirrored ceiling, and kill you.  Stay hidden while
// they're busy: a few turns in, Desire appears on the floor, and fades
// two turns later.  PUT DESIRE IN FLASK (Cliff's flask; see the gate
// guard) for 14 points.  Once they're snoring you can come out.  Leave
// before you have it, and the scene plays again next time; once you
// have it, the room stays quiet.
//----------------------------------------------------------------------

hotelRoom.step = 0       // how far the scene has gone (8: snoring)
hotelRoom.hidden = false // you're under the bed
hotelRoom.desc = function
	s = strings.hotelRoomDesc
	if self.step >= 8 then
		s += "  A young couple are snoring softly on the bed."
	else if self.step >= 3 then
		s += "  A young couple are on the bed, and very busy."
	else if self.step == 2 then
		s += "  A young couple are just inside the door, kissing."
	end if
	if self.hidden then s += "  You're hiding under the bed."
	return s
end function

hotelBed = makeScenery("bed", ["large bed", "spread", "mattress",
  "pink spread", "satin spread"], strings.hotelBedDesc, hotelRoom,
  "It's rather too big to take, and rather too occupied, or about to be.")
hotelMirror = makeScenery("mirror", ["mirrored ceiling", "ceiling",
  "reflection"], strings.hotelMirrorDesc, hotelRoom, "It's on the ceiling.")
hotelMirror.desc = function
	if goals.alive then return strings.hotelMirrorAlive
	return strings.hotelMirrorDesc
end function
hotelMirror.showsPlayer = true
hotelMirror.handleCommand = @mirror.handleCommand
hotelBathroom = makeScenery("bathroom", ["shower", "bath"],
  strings.hotelBathroomDesc, hotelRoom, "Hotels frown on that.")

hallDoor = exitOf(hotelRoom, "west")
// (its names and description are with the scenery)
hallDoor.handleCommand = function(cmd, pass)
	if self.matches(["open", "close", "shut", "lock", "unlock"], cmd) then
		if hotelRoom.hidden then
			printWrap "Not from under here."
		else if hotelRoom.step >= 2 then
			printWrap "Better not touch it till you're ready to walk out of it."
		else
			printWrap "This is no time to be playing with doors."
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

hotelMan = makePerson("young man", ["man", "husband", "guy", "couple"],
  strings.manDesc, null)
hotelWoman = makePerson("young woman", ["woman", "wife", "girl", "lady",
  "blonde", "blond", "couple"], strings.womanDesc, null)
for c in [hotelMan, hotelWoman]
	c.salient = false   // (the room text has them)
	c.talk = function(said=null)
		if hotelRoom.step >= 8 then
			printWrap "They're asleep, and you'd rather keep it that way."
		else
			printWrap "Best not to draw attention to yourself."
		end if
	end function
	c.dontKnow = function(topic)
		self.talk
	end function
	c.hear = function(said)
	end function
	c.contain = function(obj)
		self.talk
	end function
	c.canGet = function
		self.talk
		return false
	end function
	c.desc = function
		if hotelRoom.hidden and hotelRoom.step >= 4 and hotelRoom.step < 8 then
			return "From under the bed, all you can see is the underside of the mattress."
		end if
		return self.baseDesc
	end function
end for
hotelMan.baseDesc = strings.manDesc
// (Hans is a man too, but not the one you mean here)
hans.isCalled = function(s)
	if s == "man" and hotelMan.location == self.location and self.location != null then return false
	return super.isCalled(s)
end function

fireEscape = makeScenery("fire escape", ["escape", "stairs", "ladder"],
  "A rickety iron fire escape, zigzagging up the back of the hotel to a window on the second floor.  It looks as sound as anything else in this town.",
  hotelBack, "It's bolted to the hotel, more or less.")
fireEscape.handleCommand = function(cmd, pass)
	if self.matches(["climb", "climb up", "go up", "use", "enter"], cmd) or
	  ["u", "up", "climb", "climb up", "go up"].indexOf(cmd) != null then
		exitOf(hotelBack, "west").invoke
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
hotelWoman.baseDesc = strings.womanDesc

hotelRoom.hide = function
	if self.hidden then
		printWrap "You're already under the bed, as far as you can get."
	else if hans.location == self then
		printWrap strings.hotelHideHans
		self.hidden = true
	else
		printWrap strings.hotelHide
		self.hidden = true
	end if
end function
hotelRoom.comeOut = function
	self.hidden = false
	printWrap "You come out from under the bed."
end function
hotelRoom.handleCommand = function(cmd, pass)
	words = cmd.split
	underBed = words.len == 3 and words[2] == "bed" and
	  ["get", "go", "lie", "slide", "squeeze", "climb"].indexOf(words[0]) != null and
	  ["under", "beneath", "underneath", "below"].indexOf(words[1]) != null
	if ["hide", "duck", "crawl"].indexOf(words[0]) != null or underBed then
		if words.indexOf("shower") != null or words.indexOf("bathroom") != null then
			printWrap strings.hotelBathroomDesc
		else if words[0] == "crawl" and (words.indexOf("out") != null or words.indexOf("from") != null) then
			if self.hidden then self.comeOut else printWrap "You're not under anything."
		else if words[0] == "hide" and words.len > 1 and ["under", "me", "myself", "in", "beneath", "underneath", "below"].indexOf(words[1]) == null then
			printWrap "It's not nice to hide things from people."
		else
			self.hide
		end if
		return true
	end if
	if ["come out", "get out", "get up", "stand", "stand up", "unhide",
	  "emerge", "come out from under bed", "get out from under bed",
	  "leave bed", "exit from under bed", "exit"].indexOf(cmd) != null then
		if self.hidden then
			self.comeOut
			return true
		end if
		if cmd != "exit" and cmd != "get out" then
			printWrap "You're not hiding."
			return true
		end if
	end if
	if ["climb", "climb down", "climb out", "go down"].indexOf(cmd) != null or
	  (words[0] == "climb" and (words[-1] == "escape" or words[-1] == "window")) then
		exitOf(self, "east").invoke
		return true
	end if
	if cmd == "look under bed" then
		if self.hidden then
			printWrap "You're under it.  It's dusty."
		else
			printWrap "Dust, and plenty of room for a skeleton."
		end if
		return true
	end if
	if ["sleep", "lie on bed", "sit on bed", "get on bed", "get in bed", "lie down"].indexOf(cmd) != null then
		printWrap "You'd only rattle."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

hotelRoom.tick = function
	if Player.location != self then
		if self.step then
			// they've gone by the time you come back
			self.step = 0
			hotelMan.moveTo null
			hotelWoman.moveTo null
			if desire.location == self then desire.moveTo null
		end if
		self.hidden = false
		return
	end if
	if self.step == 0 and desire.location == flask then return
	if self.step >= 8 then return
	self.step += 1
	if self.step == 1 then
		printWrap strings.hotelFootsteps
	else if self.step == 2 then
		hotelMan.moveTo self
		hotelWoman.moveTo self
		printWrap strings.hotelCoupleEnter
	else if self.step == 3 then
		printWrap strings.hotelCoupleBed
	else if self.step == 4 then
		if self.hidden then printWrap strings.hotelCantSee
	else if self.step == 5 then
		printWrap strings.hotelClothes
		desire.moveTo self
		printWrap desire.descInRoom
	else if self.step == 6 then
		printWrap strings.hotelMattress
	else if self.step == 7 then
		printWrap strings.hotelSubside
		if desire.location == self then
			desire.moveTo null
			printWrap strings.hotelDesireFades
		end if
	else if self.step == 8 then
		printWrap strings.hotelSnoring
	end if
	if self.step >= 2 and self.step < 8 and not self.hidden then die strings.hotelCaught
end function
addDaemon hotelRoom

desire = makeThing("desire", ["shimmer", "shimmering desire",
  "shimmering substance", "substance"], strings.desireDesc, null)
desire.a = "some"
desire.size = 0
desire.descInRoom = function
	if self.location == hotelRoom then return "Desire shimmers on the floor beside the bed."
	return super.descInRoom
end function
// Catch the Desire in vessel (or try to).
desire.catchIn = function(vessel)
	if vessel == null then
		printWrap strings.desireSlips
	else if vessel == flask then
		if not Player.has(flask) then
			printWrap "You'd have to be holding the flask."
			return
		end if
		self.moveTo flask
		printWrap strings.desireInFlask
		scoring.awardOnce "desire", 14, "collecting a flask of Desire"
	else if vessel == elixir then
		if goals.knows("note") then
			printWrap "That flask is full of elixir.  The note says a flask of Desire, not a cocktail."
		else
			printWrap "That flask is full of elixir, and Desire doesn't care to share."
		end if
	else
		msg = "The shimmer slides off the " + vessel.name + " like smoke."
		if goals.knows("note") then msg += "  The note did say a flask."
		printWrap msg
	end if
end function
// What "flask" (or another name) means here: Cliff's flask first.
desire.vesselNamed = function(name)
	if flask.isCalled(name) and Player.has(flask) then return flask
	return Player.findObj(name, true)
end function
desire.canGet = function
	if self.location == flask then
		printWrap "It's safer in the flask."
		return false
	end if
	if Player.has(flask) then
		self.catchIn flask
	else
		self.catchIn null
	end if
	return false
end function
desire.handleCommand = function(cmd, pass)
	if self.location == hotelRoom then
		for prep in ["in", "into", "with"]
			objs = matchPrep(["put", "pour", "scoop", "catch", "collect",
			  "get", "take", "gather", "sweep"], prep, cmd)
			if objs and self.isCalled(objs[0]) then
				state.it = self.name
				vessel = self.vesselNamed(objs[1])
				if vessel == null then
					printWrap "You don't have any " + objs[1] + "."
				else
					self.catchIn vessel
				end if
				return true
			end if
		end for
		objs = matchPrep("fill", "with", cmd)
		if objs and self.isCalled(objs[1]) then
			vessel = self.vesselNamed(objs[0])
			if vessel == null then printWrap "You don't have any " + objs[0] + "." else self.catchIn vessel
			return true
		end if
		if cmd == "fill flask" then
			self.catchIn self.vesselNamed("flask")
			return true
		end if
	end if
	if self.matches(["drink", "taste", "sniff", "smell", "eat"], cmd) then
		printWrap "You haven't got the blood for it.  Which is just as well."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
desire.useWith = function(tool)
	if self.location != hotelRoom then return false
	self.catchIn tool
	return true
end function

//----------------------------------------------------------------------
// The resurrection (new).  Once all eight ingredients are in the
// Wizard's Shack (22), dropped there or carried, the wizard comes home
// from fission with his isotope rod.  He has forgotten everything:
// SHOW NOTE TO WIZARD, and he brews them, and you're alive (30
// points), the false ending.  The townspeople then welcome you back,
// and the gate guard no longer cares what you wear.
//----------------------------------------------------------------------

// Is this thing in the shack: on the floor, carried, or in something?
inShack = function(thing)
	loc = thing.location
	while loc != null
		if loc == wizardsShack then return true
		loc = loc.location
	end while
	return false
end function

resurrection = {}
resurrection.allHere = function
	for item in goals.ingredients
		if not inShack(item[1]) then return false
	end for
	return true
end function
resurrection.tick = function
	if inShack(ember) then
		scoring.awardOnce "ember", 10, "bringing the ember to the wizard's shack"
	end if
	if wizard.returned or not gnolan.doneWorking then return
	if Player.location != wizardsShack or not self.allHere then return
	wizard.returned = true
	wizard.noticed = true
	wizard.moveTo wizardsShack
	for thing in [ingredients, books]
		thing.noGetMsg = """Ah-ah,"" says the wizard, without looking.  ""Not those."""
	end for
	toad.noGetMsg = """Ah-ah,"" says the wizard, without looking.  ""He'll want to finish that sentence."""
	statuette.noGetMsg = """Ah-ah,"" says the wizard, without looking.  ""That's my bookend."""
	isotopeRod.moveTo wizardsShack
	print
	printWrap strings.wizardReturns
end function
addDaemon resurrection

isotopeRod = makeScenery("isotope rod", ["rod", "glowing rod", "isotope",
  "green rod"], strings.isotopeRodDesc, null,
  """Ah-ah,"" says the wizard.  ""Not without lead gloves.  Or lead hands, ideally.""")

wizard.returned = false   // back from fission?
wizard.desc = function
	if self.returned then return strings.wizardDescBack
	return strings.wizardDesc
end function

// Show him the note (or, if the ember burnt it, talk him round).
wizard.remember = function(withNote)
	if goals.alive then
		printWrap strings.wizardAfter
		return
	end if
	if not Player.hasSkin then
		printWrap strings.wizardNoSkin
		return
	end if
	if not resurrection.allHere then
		printWrap strings.wizardMissing
		return
	end if
	if not withNote then printWrap strings.wizardRemembersNoNote
	printWrap strings.wizardBrews
	for item in goals.ingredients
		item[1].moveTo null
	end for
	print
	printWrap strings.resurrectionText
	if hans.location == wizardsShack then printWrap strings.resurrectionHans
	goals.alive = true
	print
	scoring.awardOnce "resurrection", 30, "coming back to life"
	print
	print "      *** Congratulations! ***"
	print
	printWrap "You are a living man again.  You have scored " + state.score +
	  " out of " + state.maxScore + " points, in " + state.turns + " turns."
end function

wizard.isShowNote = function(cmd)
	words = cmd.split
	if ["show", "give", "hand", "read"].indexOf(words[0]) == null then return false
	if not self.namedIn(cmd) then return false
	for w in words
		if note.isCalled(w) then return true
	end for
	return false
end function

wizard.handleCommand = function(cmd, pass)
	if self.returned and self.isShowNote(cmd) then
		state.it = self.name
		if not Player.has(note) then
			if note.location == wizardsShack then
				printWrap "You'll have to pick up the note first."
			else
				printWrap "You don't have the note."
			end if
		else
			self.remember true
		end if
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

// Whoever bought the brooch shows it to you, if asked about it (but
// you can never get it back).
for buyer in [bartender, wizard, ian, proprietor]
	buyer.addSpeech ["brooch", "broach", "sun", "inscription"], function
		if Player.has(brooch) then
			for c in Player.charactersHere
				if c.buys then
					c.showTo brooch
					return ""
				end if
			end for
		end if
		who = brooch.location
		if not (who isa Character) or who.location != Player.location then return strings.broochNotSold
		s = strings.broochShown.replace("{Who}", who.capName)
		if goals.alive then s += "  " + strings.broochRecall
		return s
	end function
end for

// Asked about something they don't know: a line of their own, in turn
Character.shrugs = null
Character.shrugged = 0
townsfolk = {
  "bartender": ["The bartender shrugs.  ""Couldn't tell you.  I mostly hear about people's wives.""",
    """That's a new one on me,"" says the bartender, and wipes the bar some more."],
  "Ron": ["""Great question!"" says Ron, and doesn't answer it.",
    "Ron grins at you until the question goes away."],
  "Ian": ["""Couldn't say,"" says Ian.  ""If it isn't umbrellas, I just nod.""  He nods.",
    """Is it waterproof?"" asks Ian.  He seems to lose interest."],
  "proprietor": ["""I couldn't say, sir,"" says the proprietor, washing his hands of it.",
    """I'm sure sir knows best,"" says the proprietor."],
  "evangelist": ["""ZEUS knows, Brother!"" cries the evangelist.  ""But he's not TELLING!""",
    """The answer is in your HEART, Brother!"" cries the evangelist.  ""Or possibly your PURSE!"""],
  "Buff": ["""Um,"" says Buff, and thinks about it for so long that you both forget the question.",
    """I just, like, work here?"" says Buff."],
  "guard": ["Cliff shrugs, which takes a while in that armor.  ""I just do the gate.""",
    """Not my department,"" says Cliff."],
  "captain": ["""Couldn't tell you,"" says the captain.  ""That's need-to-know, and I don't.""",
    """No comment,"" says the captain, standing a little straighter."],
  "gnome guard": ["The other guard looks at the captain.  The captain looks at the other guard.  Neither of them seems to know."],
  "Gnolan": ["""Hm?"" says Gnolan.  ""Is it broken?  If it's broken, I could look at it.  Tomorrow.""",
    "Gnolan has already hurried on to thinking about something else."],
  "wizard": ["The wizard opens his mouth, stops, and looks around as if he'd left the answer somewhere.",
    """I knew that once,"" says the wizard.  ""It was a Tuesday."""]}
for c in [bartender, ron, ian, proprietor, evangelist, buff, wizard, guard, captain, gnomeGuard, gnolan]
	c.shrugs = townsfolk[c.name]
	c.dontKnow = function(topic)
		if captain.busy and self.location == caveEntrance then
			guardsTalk
			return
		end if
		printWrap guard.named(self.shrugs[self.shrugged % self.shrugs.len])
		self.shrugged += 1
	end function
end for
for c in [bartender, ron, ian, proprietor, buff]
	c.shopkeeper = true
end for

// Asked about you ("ask X about me", or "about the skeleton"): each has a
// line of their own (NAMEAboutYou in strings.txt, and one for once you're
// alive), or else the general one.
for word in ["skeleton", "skeletons", "bones", "zombie"]
	playerTopics.push word
end for
Character.aboutPlayer = function
	if goals.alive then suffix = "AboutYouAlive" else suffix = "AboutYou"
	key = self.name.lower.replace(" ", "") + suffix
	if not strings.hasIndex(key) then key = "somebody" + suffix
	return guard.named(strings[key]).replace("{Name}", self.capName)
end function
wizard.aboutPlayer = function
	return self.plan
end function
// Once you're alive, each townsperson welcomes you back, the first
// time you're in the same place (one a turn).
townWelcome = {}
townWelcome.people = [[bartender, "bartenderWelcome"], [ron, "ronWelcome"],
  [ian, "ianWelcome"], [proprietor, "proprietorWelcome"],
  [evangelist, "evangelistWelcome"], [buff, "buffWelcome"]]
townWelcome.done = {}   // name -> true, once they've welcomed you
townWelcome.tick = function
	if not goals.alive then return
	for pair in self.people
		who = pair[0]
		if who.location != Player.location or self.done.hasIndex(who.name) then continue
		self.done[who.name] = true
		printWrap strings[pair[1]]
		return
	end for
end function
addDaemon townWelcome

// Topics about the plan, after his return: reply, unless he's done it
// already, or the ember burnt the note (then he remembers anyway).
wizard.planTopic = function(reply)
	if goals.alive then return strings.wizardAfter
	if note.burnt then
		wizard.remember false
		return null
	end if
	return reply
end function

//----------------------------------------------------------------------
// More scenery: whatever the room text mentions that isn't defined with
// its own puzzle.  A place you can walk to is an extra name for its exit
// (so ENTER TAVERN works too); the rest are plain scenery.
//----------------------------------------------------------------------

// Give the exit from room in this direction more names, and a description.
nameExit = function(room, dir, altNames, desc)
	ex = exitOf(room, dir)
	ex.altNames = ex.altNames + altNames
	ex.desc = desc
end function

// Scenery with a plural name
makePluralScenery = function(name, altNames, desc, location, noGetMsg)
	thing = makeScenery(name, altNames, desc, location, noGetMsg)
	thing.plural = true
	thing.a = "some"
	return thing
end function

// Dirty water, which you can try to drink
makeWater = function(name, altNames, desc, location, drinkMsg)
	thing = makeScenery(name, altNames, desc, location, "It runs out between your fingers.")
	thing.a = "some"
	thing.drinkMsg = drinkMsg
	thing.handleCommand = function(cmd, pass)
		if self.matches(["drink", "drink from", "quaff", "sip", "taste"], cmd) then
			printWrap self.drinkMsg
			return true
		end if
		return super.handleCommand(cmd, pass)
	end function
	return thing
end function

// Dungeon (1)
makeWater "water", ["dirty water", "stream", "small stream"], strings.dungeonWaterDesc, dungeon,
  "You're not that thirsty.  Nobody has ever been that thirsty."
makeScenery "floor", ["filthy floor", "ground"], strings.dungeonFloorDesc, dungeon,
  "It's the only one the dungeon has."
eastGrate = makeScenery("east grate", ["small grate", "eastern grate", "other grate", "rusted grate", "rusty grate"],
  strings.eastGrateDesc, dungeon, "It's set firmly into the wall.")
eastGrate.handleCommand = function(cmd, pass)
	if self.matches(["open", "enter", "go", "go in", "go into", "go through", "climb through",
	  "climb", "crawl through", "crawl into"], cmd) then
		printWrap "It's rusted shut, and much too small.  You'd have to go through it one bone at a time."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
makePluralScenery "grates", ["both grates"], strings.gratesDesc, dungeon,
  "They're set firmly into the walls."

// Guard Room (4)
exitOf(guardRoom, "west").altNames = exitOf(guardRoom, "west").altNames + ["comfort station", "station"]
makePluralScenery "stools", ["stool", "wooden stools", "wooden stool", "furniture"],
  "Three-legged wooden stools, worn smooth by generations of guards sitting on the job.",
  guardRoom, "It would only slow you down, and you've sat still for fifty years already."
makePluralScenery "coffee tables", ["coffee table", "tables", "table"],
  "Low, square tables, covered in rings from the coffee that isn't here.",
  guardRoom, "They're no use to you without coffee."
makeScenery "weapons rack", ["rack", "empty rack", "empty weapons rack", "weapons"],
  strings.weaponsRackDesc, guardRoom, "It's bolted to the wall.  It's the only thing here nobody could walk off with."
makePluralScenery "steps", ["step", "stairs", "flight of steps", "short flight of steps"],
  "A short flight of stone steps, leading down to the dungeon door.",
  guardRoom, "One step at a time?  No."

// Bathroom (5)
sink = makeScenery("sink", ["porcelain sink", "basin", "faucet", "tap"], "",
  bathroom, "They'd want everything but the kitchen sink, and this isn't one.")
spider = makeScenery("spider", [], "It's a small brown spider.  It looks as surprised about the tap as you were.",
  null, "It goes back up the tap until you've stopped.")
sink.desc = function
	spider.moveTo bathroom
	return strings.sinkDesc
end function
spider.contain = function(obj)
	printWrap "It's a very small spider.  It declines."
end function
stool = makeWater("stool", ["toilet", "water", "murky water", "lavatory", "toilet water", "bowl"],
  strings.stoolDesc, bathroom, "No.  Some things are worse than death, and you'd know.")
stool.a = "a"
stool.noGetMsg = "It's plumbed in, and you'd rather not know to what."
stool.search = function
	printWrap strings.stoolSearch
	return true
end function
makeScenery "wall", ["walls", "west wall"],
  "Plaster, mostly, and mostly on the floor.", bathroom, "It's holding up the mirror."

// West of Castle (2)
makeScenery "castle", ["stone castle"], strings.castleWestDesc, westOfCastle,
  "It's a little large for your pockets."
makeWater "stream", ["water", "dirty water", "small stream", "small stream of dirty water"],
  strings.outsideStreamDesc, westOfCastle, "You've seen where it's been."
nameExit westOfCastle, "west", ["shack", "small shack", "run-down shack", "small run-down shack"], strings.shackOutsideDesc
nameExit westOfCastle, "north", ["town", "small town"],
  "A small town, just past the castle gate.  Smoke is rising from its chimneys, or possibly its tavern."
nameExit westOfCastle, "south", ["forest", "trees", "woods"],
  "It appears to be a forest.  It has the trees for it."

// Run-Down Shack (3)
gum = makeScenery("gum", ["chewed gum", "chewing gum", "piece of gum", "bit of gum",
  "wad", "wad of gum"], strings.gumDesc, shack, strings.gumNoGet)
gum.handleCommand = function(cmd, pass)
	for prep in ["with", "from", "off"]
		objs = matchPrep(["get", "take", "pull", "pick", "pry", "scrape", "remove"], prep, cmd)
		if objs and self.isCalled(objs[0]) then
			printWrap self.noGetMsg
			return true
		end if
	end for
	if self.matches(["pull", "pick", "pry", "scrape", "remove", "chew", "eat"], cmd) then
		printWrap self.noGetMsg
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
makeScenery "north wall", [], "Weathered planks, held up by a great deal of chewed gum.",
  shack, "It's holding up the roof, which is over your head."
makePluralScenery "walls", ["wall", "wooden walls", "wooden wall", "boards", "spit", "sweat"],
  "Weathered planks, held together with spit, sweat, and (on the north side) gum.",
  shack, "One good tug, and you'd have a pile of boards and no shack."
makeScenery "castle", [], "Through the crooked door you can see the castle, to the east.",
  shack, "It's a little large for your pockets."
nameExit shack, "south", ["forest", "trees", "woods"], "The forest starts just south of here."

// Castle Gate (6)
nameExit castleGate, "north", ["town", "street", "main street", "center street"],
  "The town's one street runs north from here, with a tavern on it, and hardly anything else."
nameExit castleGate, "west", ["fields", "field", "shack", "shacks", "run-down shack"],
  "Some fields, long gone to weeds, with a run-down shack leaning at the far side of them."
nameExit castleGate, "east", ["foothills", "hills", "mountains", "mountain", "mountain range", "rolling foothills"],
  strings.mountainsDesc
makeScenery "gatepost", ["post", "gate post"], strings.gatepostDesc, castleGate,
  "It's holding up the gate."

// South End of Town (8)
nameExit southEnd, "west", ["tavern"], strings.tavernOutsideDesc
nameExit southEnd, "east", ["ron company", "ron", "company", "shop", "store"],
  "A narrow shop with a sign over the door that reads, ""Ron Company.""  The window is full of things with cranks on."
nameExit southEnd, "north", ["shops", "more shops", "town"], "There are more shops up the street, to the north."
nameExit southEnd, "south", ["castle gate", "gate", "castle"],
  "The castle gate is at the south end of the street, with the castle glowering over it."

// The street, wherever there is one
for room in [southEnd, inTown, uptown, northEnd]
	makeScenery "street", ["road", "main street"], strings.streetDesc, room,
	  "The town only has the one."
end for

// Tavern (7)
makeScenery "table", ["tables", "ladies table", "ladies' table"], strings.tavernTableDesc,
  tavern, "It has a lot of beer on it, and most of a card game."
tavernSticks = makePluralScenery("sticks", ["stick", "weeds", "weed", "sticks and weeds"], "",
  tavern, "One of the ladies raps you on the knuckles.  ""Those are his.""")
tavernSticks.desc = function
	if nilrem.location == tavern then return strings.sticksDesc
	return "He's left his sticks and weeds on the table.  Without him, they're just sticks and weeds."
end function
phraseNames["sticks and weeds"] = "sticks"
makeScenery "coaster", ["folded coaster"], "It's folded in four, and squashed flat.  It used to say something about beer.",
  tavern, "The table would tip, and there's a lot of beer on it."
tavernFlower = makeScenery("flower", ["daisy"], "", tavern,
  "One of the ladies puts a hand over it.  ""He made that for me,"" she says.")
tavernFlower.desc = function
	if nilrem.location == tavern then return "It's a small white daisy, a little bent from being up a sleeve."
	return "The ladies have put it in an empty mug, where it's doing its best."
end function
makeScenery "smoke", ["gloom", "haze"], "It hangs in the air so thickly that you could lean on it.  Several people are.",
  tavern, "It curls between your fingers and out the other side."
makePluralScenery "lights", ["light", "flashes", "flash", "flashes of light", "little flashes", "sparks", "spells", "magic"],
  "Little flashes of light, the sort that comes free with a book called ""Magic for Beginners.""",
  tavern, "They're gone before you can close your hand."

// In Town (10), and the palace, which looks different from each place
nameExit inTown, "east", ["umbrella shop", "shop", "store"], strings.umbrellaShopOutsideDesc
nameExit inTown, "west", palaceNames, strings.palaceDescTown
nameExit grasslandsNearTown, "west", palaceNames, strings.palaceDescFar
nameExit grasslandsBreeze, "west", palaceNames, strings.palaceDescBreeze
nameExit grasslandsWind, "west", palaceNames, strings.palaceDescWind

// Grasslands (18-21)
nameExit grasslandsNearTown, "east", ["town"], "The town is just to the east, all one street of it."
for room in [grasslandsNearTown, grasslandsBreeze, grasslandsWind, grasslandsNearPalace]
	grass = makeScenery("grass", ["grasses", "short grasses", "short grass", "grasslands", "ground"],
	  strings.grassDesc, room, "You pull up a blade of it.  The rest look on, appalled.")
	if room == grasslandsWind or room == grasslandsNearPalace then grass.desc = strings.grassWindyDesc
end for
makeScenery "breeze", ["wind", "slight breeze", "air"], strings.breezeDesc, grasslandsBreeze,
  "It slips through your fingers, and keeps going."
makeScenery "wind", ["breeze", "air"], strings.strongWindDesc, grasslandsWind,
  "It slips through your fingers, and nearly takes them with it."

// Nametags (11, 14)
makeScenery "nametag", ["name tag", "tag", "ian's nametag", "ian's name tag"], strings.ianNametagDesc,
  umbrellaShop, "Ian needs it, in case he forgets."
makeScenery "nametag", ["name tag", "tag", "buff's nametag", "buff's name tag"],
  "It says ""Buff,"" and the dot she's added over the U is a little heart.",
  mcSlop, "It's pinned to Buff, who wouldn't care for that."

// The -R-Us store (12)
makePluralScenery "furs", ["fur", "plush furs", "carpet", "rug", "floor"], strings.fursDesc,
  rusShop, "The proprietor is standing on one end of them."
makeScenery "ceiling fan", ["fan", "ceiling"], strings.fanDesc, rusShop,
  "It's on the ceiling, and it's moving."
makeScenery "music", ["light music", "speaker", "speakers"], strings.shopMusicDesc, rusShop,
  "It's already stuck in your head.  That's as near as you'll get."

// Uptown (13): the store answers to its name of the moment
nameExit uptown, "east", ["mcslop", "restaurant", "mcslop restaurant", "eatery"], strings.mcSlopOutsideDesc
nameExit uptown, "north", ["building", "one more building"],
  "It's a tall, thin building at the end of the street.  From here, you can't read the sign."
storeWay = exitOf(uptown, "west")
storeWay.desc = function
	return strings.rusOutsideDesc.replace("{store}", rusShop.name)
end function
storeWay.isCalled = function(s)
	if super.isCalled(s) then return true
	shop = rusShop.name.lower
	return [shop, shop + " store", shop.split("-")[0], "store", "shop", "r-us", "-r-us",
	  "-r-us store"].indexOf(s) != null
end function
zeus = makeScenery("Zeus", ["zeus", "sky", "god"], strings.zeusDesc, uptown,
  "Better men than you have tried.  They're mostly constellations now.")
zeus.a = ""

// North End of Town (15): the hotel, and its clerk
hotelDoor.altNames = hotelDoor.altNames + ["building"]
clerk = makePerson("clerk", ["desk clerk", "hotel clerk"], strings.clerkDesc, northEnd)
clerk.salient = false
clerk.talk = function(said=null)
	printWrap strings.clerkTalk
end function
clerk.dontKnow = function(topic)
	self.talk
end function
clerk.noStock = function(objStr)
	self.talk
end function

// Asked about you, these have only their usual reply (see Character.aboutPlayer)
for c in [serpent, dragon, warriors, tribespeople, gnomes, hotelMan, hotelWoman, clerk, chief]
	c.aboutPlayer = function
		if refEquals(self, chief) then self.dontKnow "you" else self.talk
		return ""
	end function
end for

// The forest (23-25, 29)
nameExit edgeOfForest, "north", ["shack", "run-down shack"], strings.shackOutsideDesc
makePluralScenery "trees", ["tree", "forest", "woods", "darned trees"], strings.edgeTreesDesc,
  edgeOfForest, "They were here first."
makePluralScenery "trees", ["tree", "forest", "woods"], strings.pathTreesDesc,
  forestPath, "They were here first."
makePluralScenery "trees", ["tree", "forest", "woods"], strings.forkTreesDesc,
  forkInPath, "They were here first."
makePluralScenery "trees", ["tree", "forest", "woods", "gloom"], strings.gloomTreesDesc,
  forestGloom, "They were here first, and by the look of them, they'll be here last."
noPathMsg = "You can only take a path in a metaphorical sense."
makeScenery "path", ["trail"], "It leads south, in among the trees.", edgeOfForest, noPathMsg
makeScenery "path", ["trail"], "It's narrow but well worn, and curves from north to southeast.", forestPath, noPathMsg
makeScenery "path", ["paths", "fork", "trail"], strings.forkDesc, forkInPath, noPathMsg
makeScenery "path", ["trail"], "What you can see of it bends from west to southeast.", forestGloom, noPathMsg

// Ugo's cave (54)
nameExit cave, "south", ["entrance", "cave entrance", "opening", "hills"], "Through the cave mouth, to the south, you can see (you guessed it) hills."
makePluralScenery "paintings", ["painting", "crude paintings", "cave paintings", "stick figures",
  "stick figure", "figures", "walls", "wall", "beasts"], strings.paintingsDesc, cave,
  "They're painted on the cave, and the cave is staying."
makePluralScenery "twigs", ["twig"], "They're Ugo's toothpicks.  He keeps the used ones in with the unused ones.",
  cave, "You've seen where they've been."
fireplace = makeScenery("fireplace", ["stone fireplace", "hearth"], strings.fireplaceDesc, cave,
  "It's made of rock, and Ugo hasn't offered you that one.")
ugoFire = makeScenery("fire", ["small fire", "ugos fire", "flames"], "It's a small, homely fire, the sort you invent on a rainy afternoon.",
  cave, "You'd only get the hot part.")
fireplace.handleCommand = function(cmd, pass)
	objs = matchPrep(["get", "take"], "from", cmd)
	if objs and self.isCalled(objs[1]) and ugoFire.isCalled(objs[0]) then
		return not ugoFire.canGet
	end if
	return super.handleCommand(cmd, pass)
end function
ugoFire.contain = function(obj)
	if obj isa Character then return super.contain(obj)
	printWrap "It would be a waste of a perfectly good " + obj.name + "."
end function
fireplace.contain = @ugoFire.contain
makeScenery "pyramid", ["beer can pyramid", "beer cans", "beer can", "cans", "can", "can pyramid"],
  strings.pyramidDesc, cave, "Ugo growls, deep in his chest.  It must have taken him years."

// The Wizard's Shack (22)
makeScenery "shack", ["palace", "simple shack", "chimney", "room", "wall", "walls", "ceiling"],
  strings.wizardsShackScenery, wizardsShack, "The wizard is using it."

// Edge of World (17)
edgeDrop.altNames = edgeDrop.altNames + ["edge of world", "world", "superstructure", "blue grid",
  "glowing blue grid", "glowing grid", "ground"]
edgeDrop.desc = strings.edgeOfWorldScenery

// The jungle (26-29, 31-38, 55)
makeJungle = function(room, desc)
	return makePluralScenery("trees", ["tree", "jungle", "forest", "undergrowth"], desc, room, "They were here first.")
end function
jungleTrees = makeJungle(jungleVines, "They're as big around as... well, you've heard.  Vines hang from them, and strange plants crowd around their feet.")
makePluralScenery "plants", ["plant", "exotic plants", "exotic plant"], strings.exoticPlantsDesc, jungleVines,
  "The one you reach for leans away.  The one next to it leans closer."
makeHangingVines = function(room, desc)
	vines = makePluralScenery("vines", ["vine", "hanging vines", "hanging vine"], desc, room,
	  "You give one a good tug.  It's fastened to something a long way up, and it stays fastened.")
	vines.isCalled = function(s)
		if s == "vine" and Player.has(vine) then return false   // (you mean yours)
		return super.isCalled(s)
	end function
	vines.handleCommand = function(cmd, pass)
		if self.matches(["pull", "pull on", "yank", "break", "pull down"], cmd) then
			printWrap self.noGetMsg
			return true
		end if
		if self.matches(["climb", "climb up"], cmd) then
			printWrap "You get a few feet up, lose your grip, and arrive back where you started, a little faster."
			return true
		end if
		return super.handleCommand(cmd, pass)
	end function
end function
makeHangingVines jungleVines, strings.hangingVinesDesc
makeHangingVines jungleNarrow, "There are a few here too, every bit as firmly rooted as the ones up the path."
makeJungle jungleNarrow, "They lean in close here, as though they were waiting to see what happens to you."
makePluralScenery "birds", ["bird", "jungle birds", "beasts", "beast", "sounds"],
  "You can hear them, but not see them.  They can probably see you.", jungleNarrow,
  "You'd have to find one first."
makeScenery "hissing", ["hiss", "low hissing", "dangerous hissing", "sound"],
  "It comes from somewhere to the northwest.  It doesn't sound like a leaky pipe.", jungleNarrow,
  "It's only a sound.  It's what's making it that you should worry about."
monkey = makeScenery("monkey", ["small monkey", "blind monkey"],
  "It's long gone, off to the northeast, by ear.", jungleNarrow, "It's long gone, off to the northeast.")
monkey.isCalled = function(s)
	return serpent.monkeyGone and super.isCalled(s)
end function
serpent.altNames = serpent.altNames + ["hissing"]
makeJungle deadEnd, "They stand in a ring around the clearing, with no way through but the way you came."
makeScenery "clearing", ["tiny clearing", "ground"], "It's tiny, and most of it is serpent.", deadEnd, "The serpent is using it."
makePluralScenery "animals", ["animal"], "They've all gone very quiet.  They know something.", deadEnd, "They're hiding, and they're better at it than you."
makeJungle grassyPath, "They stand well back from the grass, as if they'd been told to."
makeScenery "pit", ["spike pit", "spikes", "trap"], "There's no sign of it.  He even matched the grass.",
  grassyPath, "It's gone.  Let it go."
makeScenery "grass", ["ground", "soft grass", "green grass", "turf"], strings.turfDesc, grassyPath,
  "It would be a shame.  Somebody went to a lot of trouble."
makeJungle anotherFork, "They're thick on every side, and every one of them seems to be keeping time with the drum."
makeScenery "drum", ["drums", "booming", "drumbeat", "sounds", "jungle sounds"],
  "You can't see it from here, but you can feel it in your ribs.  It's coming from the east.", anotherFork,
  "You'd have to go east and find it."
makePluralScenery "trees", ["jungle", "forest"], "They stand shoulder to shoulder between the huts.  Nothing's getting through there.",
  village, "They were here first."
makeScenery "bonfire", ["fire", "flames"], strings.bonfireDesc, village, "It's hot, it's busy, and it's theirs."
makePluralScenery "huts", ["hut", "grass huts", "grass hut", "village"], strings.hutsDesc, village,
  "Somebody lives there."
makeScenery "clearing", ["ground"], "It's been stamped flat by a great deal of dancing.", village, "The warriors are dancing on it."
makeScenery "drum", ["drums"], "It's going somewhere behind the huts, steadily and not very well.", village,
  "It's behind the huts, and so is whoever's playing it."
makeJungle thickJungle, "They go up, and up, and then they go up some more.  You get dizzy just looking."
makePluralScenery "ferns", ["fern", "giant ferns", "giant fern"],
  "They're ferns, but nobody seems to have told them when to stop.", thickJungle, "It's bigger than you are."
giantFlower = makeScenery("flower", ["giant flower", "huge flower", "petals"], strings.giantFlowerDesc, flowerPath,
  "You'd need a wheelbarrow.")
giantFlower.handleCommand = function(cmd, pass)
	if self.matches(["enter", "climb", "climb in", "climb into", "get in", "get into", "go in", "go into",
	  "jump in", "jump into", "bathe in", "sit in", "take bath in"], cmd) then
		printWrap "You climb in, and sit among the petals for a while.  It's very relaxing.  You climb out again, smelling faintly of soap."
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
makePluralScenery "bees", ["bee"], "There aren't any about, and you've decided not to wait.", flowerPath,
  "Imagining them was quite enough."
makeJungle flowerPath, "Next to that flower, they look almost ordinary."
makeScenery "tree", ["gargantuan tree", "huge tree", "trunk"], strings.gargantuanTreeDesc, treeBase, "It's rather attached to the place."
makeScenery "bark", ["claw marks", "marks", "scratches", "rough bark"], strings.clawedBarkDesc, treeBase,
  "You'd need claws like the ones that got here first."
makePluralScenery "noises", ["noise", "sounds", "faint noises"],
  "It's something between a snore and a growl, and it's coming from the cave.", treeBase, "They're only noises.  So far."
nameExit treeBase, "north", ["cave", "tree cave", "opening", "hollow", "blackness"],
  "You peer into the opening.  It's as black as a boot in there, and it smells like one that's been on fire."
makeScenery "limb", ["branch", "tree", "bark", "rough bark"], "It's as wide as a carriage seat, and about as comfortable.",
  inTree, "You're sitting on it."
makeScenery "bed", ["earth", "leaves", "mattresses", "mattress", "posturpedic mattresses", "soft bed", "floor"],
  strings.denBedDesc, dragonsDen, "The dragon is particular about its bedding."
makeScenery "smoke", ["air", "cave"], "It hangs in the air like smoke.  You were warned.", dragonsDen,
  "It curls between your fingers and out the other side."

// The paths, wherever they aren't an exit's name
for entry in [
  [jungleVines, "It's not much of a path.  It heads north and southwest."],
  [jungleNarrow, "It gets narrower as it goes, as if it were having second thoughts."],
  [deadEnd, "It ends here.  It's in good company."],
  [grassyPath, "It runs northwest and east, over the smoothest grass you've ever walked on."],
  [anotherFork, "It goes east, southeast, and west.  The drumming is to the east."],
  [thickJungle, "There's a path to the northwest, at least."],
  [flowerPath, "It's a small path, running west."],
  [treeBase, "It leads away to the east, which seems like a sound idea."],
  [foothills, "Paths wind off between the hills to the northeast and the east."],
  [midHills, "It winds between the hills, north and southwest."],
  [cliffBase, "One path goes west, toward town, and the other southwest."],
  [caveEntrance, "It leads back down the mountain."]]
	makeScenery "path", ["paths", "trail"], entry[1], entry[0], noPathMsg
end for

// The hills (39-45)
noHillsMsg = "You're strong, for a man of your build, but not that strong."
makePluralScenery "hills", ["hill", "foothills", "terrain", "ground"],
  "They go up and down and... no.  You'd better not look again.", foothills, noHillsMsg
makePluralScenery "mountains", ["mountain", "mountain range"], strings.mountainsDesc, foothills, noHillsMsg
nameExit foothills, "west", ["castle", "castle gate", "flatter ground"], "The castle stands on the flatter ground to the west."
makePluralScenery "hills", ["hill", "foothills"], "They crowd up against the foot of the mountains, like children around a schoolteacher.",
  hillsBelowCave, noHillsMsg
makePluralScenery "mountains", ["mountain", "mountain range"], "This close, you can't see the top.  You can't see much else, either.",
  hillsBelowCave, noHillsMsg
makeScenery "sun", ["sky", "eastern sky"], "It's behind the mountains, and hasn't moved all day.  It's a wonder it gets paid.",
  hillsBelowCave, "It's the wrong size, and the wrong temperature."
nameExit hillsBelowCave, "up", ["cave", "largish cave", "trail", "path"],
  "A trail climbs up to a largish cave in the mountainside.  A faint clanking drifts down from it."
makePluralScenery "hills", ["hill", "foothills", "mountains", "mountain"], "You're in the middle of them.  There are hills in every direction, and more behind those.",
  midHills, noHillsMsg
makePluralScenery "hills", ["hill"], "They're ordinary hills, but for the crack in them.", fissure, noHillsMsg
makeScenery "mountain", ["mountains"], strings.fissureMountainDesc, fissure, noHillsMsg
makeScenery "cliff", ["cliff face", "rock", "rock face"], "It looms.  It's very good at it.", cliffBase, noHillsMsg
nameExit cliffBase, "north", ["cave", "small cave"], "It's a small cave, set into the cliff.  A little smoke drifts out of it, and a smell of beer."
nameExit cliffBase, "west", ["town"], "You can't see the town from here, only the path that leads to it."
nameExit cliffBase, "southwest", ["fissure", "steaming fissure"], "You can see a wisp of its steam, off to the southwest."
makePluralScenery "hills", ["hill", "knoll", "heady knoll"], "It's a very heady knoll.  You feel a little giddy.", hotelBack, noHillsMsg
nameExit hotelBack, "west", ["hotel", "happy hotel", "window"], strings.hotelBackScenery
nameExit hotelRoom, "east", ["fire escape", "window"], "The window opens onto the fire escape."
nameExit hotelRoom, "west", ["door"], "It leads out through the hotel, to the street."

// The gnomes' cave (45, 46)
makePluralScenery "mountains", ["mountain", "peak", "crystal", "ice"], strings.icyPeakDesc, caveEntrance, noHillsMsg
makePluralScenery "contraptions", ["contraption", "odd contraptions", "machinery", "sounds"],
  "From out here you catch only glimpses: a wheel, a spark, something going up that ought to be going down.",
  caveEntrance, "They're inside, and the guards aren't."
makePluralScenery "little people", ["people"], "They seem to be gnomes, and they seem to be in a hurry.", caveEntrance,
  "They're inside, and the guards aren't."
shaftWay.desc = "It's a large cave, and a noisy one.  Two guards stand in front of it."
captain.altNames = captain.altNames + ["coat", "red coat", "bright red coat", "buttons", "metal buttons"]
gnolan.altNames = gnolan.altNames + ["overalls"]
makeScenery "shaft", ["cave", "sunlight", "top", "open top", "sky"], strings.shaftDesc, gnomeShaft, "It's mostly made of nothing."
makePluralScenery "blueprints", ["blueprint", "buckets", "bucket", "cranks", "crank"],
  "They go by too fast to get a good look at.", gnomeShaft, "The gnome who has it isn't about to stop."

// The Mountain Top (50) and the ship (51-53)
snowman.altNames = snowman.altNames + ["fangs", "claws"]
makeScenery "ship", ["metal ship", "spaceship", "orbit"], strings.orbitingShipDesc, mountainTop,
  "Your arms are long, but it's a good deal farther than that."
makeScenery "mountain", ["top", "peak", "snow", "snowdrift", "drift"],
  "It's all ice and snow, and it's all downhill from here.", mountainTop, "It would only melt, and you'd only be sorry."
exitOf(mountainTop, "down").desc = "A smooth chute of ice, curling away down the mountain to the hills."
makeScenery "locker", ["equipment locker", "wall", "walls", "equipment"],
  "It's made of dull grey metal, and it's just your size.", locker, "You're in it."
nameExit locker, "east", ["door", "locker door", "corridor"], "The door leads out to the corridor."
exitOf(locker, "east").handleCommand = function(cmd, pass)
	if self.matches(["close", "shut"], cmd) then
		printWrap strings.lockerDoorShut
		return true
	end if
	return super.handleCommand(cmd, pass)
end function
nameExit corridor, "west", ["door", "locker"], "The door is marked ""Equipment."""
nameExit corridor, "east", ["transporter room"], "The transporter room is just across the corridor."
nameExit transporterRoom, "west", ["door", "corridor"], "It leads out to the corridor."
makeScenery "walls", ["wall", "metal", "grey metal", "room"], strings.shipMetalDesc, transporterRoom,
  "It's holding the outside out."

// The inner castle (56-59)
fountain.altNames = fountain.altNames + ["cobwebs", "cobweb"]
nameExit courtyard, "south", ["hall", "castle hall", "castle", "doors", "great doors"],
  "The great oak doors of the castle hall stand ajar.  They've been waiting for somebody to come in, or somebody to come out."
makeScenery "courtyard", ["square"], "It's a broad square, open to the sky, and very quiet.", courtyard, "It's staying right here."
nameExit castleHall, "north", ["courtyard"], "Daylight slants in from the courtyard."
nameExit castleHall, "east", ["archway", "machinery"],
  "Through the archway comes a faint clanking and hissing, and now and then a small puff of steam."
makePluralScenery "rafters", ["rafter", "ceiling"], "They're great oak beams, black with old smoke, and hung with banners.",
  castleHall, "They're holding up the roof."
displayPart.altNames = displayPart.altNames + ["glass displays", "glass display"]
nameExit mechRoom, "west", ["hall", "castle hall"], "The hall is back that way, where it's quieter."
makePluralScenery "walls", ["wall", "chamber"], "Smooth, round, and pale, with a sconce every few feet.", sleepChamber,
  "They're keeping the noise out."

//----------------------------------------------------------------------
// Scoring (points as in the original, which awards them for these)
//----------------------------------------------------------------------

state.maxScore = 400

scoring = {}
scoring.awarded = {}   // what's been scored already
scoring.awardOnce = function(key, points, forWhat)
	if self.awarded.hasIndex(key) then return
	self.awarded[key] = true
	awardPoints points, forWhat
end function
scoring.tick = function
	if hans.location == westOfCastle then
		self.awardOnce "hans", 5, "getting Hans out of the castle"
	end if
	if Player.location == castleGate then
		self.awardOnce "gate", 15, "making it to the castle gate"
	end if
	if Player.location == wizardsShack then
		self.awardOnce "wizard", 8, "getting past the gale to the wizard"
	end if
end function
addDaemon scoring

//----------------------------------------------------------------------
// Goals: the big goal, plus the next step.  A step shows only once
// someone has told you about it (goals.learn), never from game state
// you haven't discovered.  It says what to do, not how.  After the
// resurrection it stops helping: finding the Baroness is up to you.
//----------------------------------------------------------------------

goals = {}
goals.learned = {}   // what you've been told: "wizard", "gale", "brain", ...
goals.alive = false  // (set by the resurrection)

goals.learn = function(key)
	self.learned[key] = true
end function
goals.knows = function(key)
	return self.learned.hasIndex(key)
end function

// The note's list: [what it says, the thing that satisfies it (null
// until that ingredient exists in the game)]
goals.ingredients = [
  ["1 pt. Healing Elixir", elixir],
  ["1 Heart of Ice", heartOfIce],
  ["1 Flame 560 deg.", ember],
  ["1 lb. Bedrock", bedRock],
  ["1 qt. West Wind", westWind],
  ["1 flask Desire", desire],
  ["3 drops Poison Saliva", saliva],
  ["Navel Lint from a Green Dragon", lint]]

// The next steps, as a list of sentences.
goals.nextSteps = function
	castle = [dungeon, guardRoom, bathroom]
	if castle.indexOf(Player.location) != null and not scoring.awarded.hasIndex("gate") then
		return ["Get out of this dungeon."]
	end if
	steps = []
	if gnolan.doneWorking then
		if not self.knows("note") then steps.push "Go back to the wizard and show him how you turned out."
	else if gnolan.treatment > 0 then
		steps.push "Hold still and let Gnolan work."
	else if gnolan.expecting and not wizard.brainDone then
		steps.push "Bring the wizard a brain, then go back to Gnolan."
	else if self.knows("gnolan") then
		steps.push "Find Gnolan, the gnome inventor in the hills east of the castle, and get him to regrow your flesh."
	else if wizard.brainDone then
		steps.push "Ask the wizard what comes next."
	else if self.knows("brain") then
		steps.push "Bring the wizard a brain."
	else if scoring.awarded.hasIndex("wizard") then
		steps.push "See what the wizard can do for you."
	else if self.knows("gale") then
		steps.push "Get past the gale to the wizard's palace, west of town."
	else if self.knows("wizard") then
		steps.push "Find the wizard, who lives in the palace west of town."
	else
		steps.push "Find someone who can help you.  Somebody in town must know something."
	end if
	if self.knows("skin") and not Player.hasSkin then steps.push "Get some skin to cover your flesh."
	return steps
end function

// What you have to buy, all told (here, as the captain's gift loses its price)
goals.fullCost = brain.price + vegOMatic.price + skin.price + charm.price

// Have you missed a chance you can't get back?  (Something burnt, or you
// can no longer afford what you still need.  Wasting the Veg-O-Matic is
// all right: the guards let you in once the wizard has sent you.)
goals.stuck = function
	for thing in [umbrella, charm, brain, skin, vegOMatic]
		if thing.burnt then return true   // (by the ember)
	end for
	if sandwich.burnt and not dragon.coma then return true
	if ui.inMiniMicro then return false   // (you can always earn more at McSlop)
	need = 0
	if not wizard.brainDone and not brain.bought then need += brain.price
	if not vegOMatic.bought then need += vegOMatic.price
	if not skin.bought then need += skin.price
	// (at its normal price the brooch can't cover the charm as well; that
	// isn't the player's doing, so don't count it where there's no mini-game)
	if not charm.bought and brooch.value >= self.fullCost then need += charm.price
	have = Player.cash
	if flame.bought and flame.location != null then have += flame.price   // (he'll take it back)
	if brooch.location != null and not (brooch.location isa Character) then have += brooch.value
	for thing in trash.hiddenThings
		if refEquals(thing, brooch) then have += brooch.value
	end for
	return have < need
end function

Player.showGoals = function
	if guard.quizPassed then
		printWrap "You are Sir Ossian, a living knight again.  What more could you want?"
		return
	end if
	if goals.alive then
		printWrap "You are a living knight again.  What more could you want?"
		return
	end if
	if gnolan.doneWorking then
		printWrap "You're a zombie now, which is progress.  Your goal is still to be a real, living man again."
	else
		printWrap "You're a skeleton, and you'd rather not be.  Your goal: to be a real, living man again."
	end if
	if goals.knows("note") then
		printWrap "Gather what the wizard's note asks for:"
		for item in goals.ingredients
			mark = char(9744)
			if item[1] != null and (Player.has(item[1]) or inShack(item[1])) then mark = char(9745)
			print "   " + mark + " " + item[0]
		end for
		if not Player.hasSkin then printWrap "And get some skin to cover your flesh."
	else
		steps = goals.nextSteps
		printWrap "Next: " + steps[0]
		for step in steps[1:]
			printWrap "Also: " + step
		end for
	end if
	if goals.stuck then printWrap "You have a nagging feeling you've missed your chance somewhere."
end function

//----------------------------------------------------------------------
// Main program
//----------------------------------------------------------------------

showIntro = function
	ui.startScreen
	print
	print "                            ONCE A KNIGHT"
	print "                         An Interactive Fable"
	print
	printWrap strings.intro
	print
	waitForReturn
	print
end function

// Bring the status bar and background sound up to date.  The bar mustn't
// give away more than LOOK and EXITS would.
updateUI = function
	room = Player.location
	place = room.name
	exits = null
	if not Player.canSee then
		place = "(You can't see)"
	else if room.isLit then
		exits = []
		for ex in room.obviousExits
			name = shortExitName(ex.name)
			if exits.indexOf(name) == null then exits.push name
		end for
	end if
	ui.setStatus place, exits, state.score
	if state.dead then ui.setSound null else ui.setSound room.ambience
end function

// "northeast" -> "NE"
shortExitName = function(name)
	for kv in dirAbbrevs
		if kv.value == name then return kv.key.upper
	end for
	return name.upper
end function

// Our own main loop, in place of the library's: the same, but it keeps the
// status bar and sounds up to date.
playGame = function(intro=null)
	textAdventure.introFunc = @intro   // (for RESTART)
	ui.setUp gameDir
	saveLoad.takeSnapshot
	if @intro != null then intro
	look
	while not state.done
		updateUI
		if state.dead then
			afterDeath
			continue
		end if
		print
		line = inputLine(state.prompt)
		if line == null then return   // (end of input: only in the CLI)
		handleInput line
	end while
	ui.tearDown
end function

Player.moveTo dungeon
playGame @showIntro
