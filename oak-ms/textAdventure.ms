// textAdventure.ms
//
// A small library for making text adventures in MiniScript.
//
// Usage: import "textAdventure", copy its names into globals if you like
// (see useGlobals below), build your world out of Room, Exit, Thing and
// friends, then call run.
//
// Environment variables (handy for automated play-testing):
//   TA_FAST   if set (and not "0"), pause() returns immediately
//   TA_SEED   if set, seeds the random number generator
//   TA_LOG    path of the playtest log (see enableLog); "0" turns it off

//----------------------------------------------------------------------
// Settings and shared state
//----------------------------------------------------------------------

import "mapUtil"
import "stringUtil"

screenWidth = 79
fastMode = env.get("TA_FAST", "0") != "0"
if env.hasIndex("TA_SEED") then rnd val(env.TA_SEED)

// Game state shared between the library and the game.  (Kept in a map so
// that a game which copies our names into its own globals still sees and
// changes the same values.)
state = {}
state.it = ""             // name of the object last referred to
state.done = false        // set to true to end the main loop
state.turns = 0           // number of turns taken
state.lastCommand = ""    // last command executed, for "again"
state.pendingVerb = null  // verb waiting for an object ("Get what?")
state.prompt = ">"
state.prefix = ""         // text printWrap puts before its next message
state.logPath = null      // playtest log file, if enabled (see enableLog)
state.lastExit = null     // exit the player went through this turn, if any

// Objects with a .tick method, called once after every turn.
daemons = []

//----------------------------------------------------------------------
// Output utilities
//----------------------------------------------------------------------

printWrap = function(s)
	"Print the given string, word-wrapped to screenWidth."
	if s == null then return
	s = state.prefix + s
	state.prefix = ""
	for para in str(s).split(char(10))
		while para.len > screenWidth
			// break at the last space that fits (or hard-break a long word)
			pos = screenWidth
			while pos > 0 and para[pos] != " "
				pos -= 1
			end while
			if pos == 0 then pos = screenWidth
			line = para[:pos]
			while line and line[-1] == " "
				line = line[:-1]
			end while
			print line
			para = para[pos:]
			while para and para[0] == " "
				para = para[1:]
			end while
		end while
		print para
	end for
end function

printIfNonEmpty = function(s)
	if s then printWrap s
end function

pause = function(seconds)
	"Wait the given number of seconds (unless in fast mode)."
	if not fastMode then wait seconds
end function

waitForReturn = function(msg="[Press Return.]")
	"Wait for the user to press Return.  (Consumes one line of input.)"
	input msg
end function

//----------------------------------------------------------------------
// Playtest log
//
// When enabled, every command the game fails to understand, and every
// player comment (a line starting with "*"), is appended to a text file,
// one line each:
//     FAILED | Dungeon | free hans | I don't know the word "free".
//     NOTE   | Dungeon | free hans | should be able to free Hans with the key
// (the third field is the command, or for a note, the last command).
// A line already in the log is not added again, so replaying a session
// doesn't fill it with copies.
//----------------------------------------------------------------------

enableLog = function(path)
	"Turn on the playtest log, writing to path.  The TA_LOG environment " +
	"variable, if set, overrides path; TA_LOG=0 turns the log off."
	path = env.get("TA_LOG", path)
	if path == "0" or path == "" then path = null
	state.logPath = path
end function

logEntry = function(kind, cmd, detail)
	if not state.logPath then return
	room = "-"
	if Player.location then room = Player.location.name
	line = [(kind + "      ")[:6], room, cmd, detail].join(" | ")
	if file.exists(state.logPath) then
		if file.readLines(state.logPath).indexOf(line) != null then return
	end if
	f = file.open(state.logPath, "a")
	if f == null then return
	f.writeLine line
	f.close
end function

//----------------------------------------------------------------------
// Strings files
//
// A game can keep its long text (room descriptions and the like) in a
// plain text file instead of in string literals.  Each entry is a key,
// a colon, and the text, which may go on for any number of lines and
// ends at a blank line (or the end of the file):
//
//     dungeonDesc: The sound of dripping water pervades this dark and
//     damp dungeon, as is often the case in dark and damp dungeons.
//
// The lines are joined with one space, or two after a line ending in
// . ! or ? (perhaps followed by a quote or parenthesis), so sentences
// keep their two spaces however the text is wrapped.  Lines starting
// with # between entries are comments.  loadStrings returns a map from
// key to text, so a game can say strings.dungeonDesc; a misspelled key
// is then an error rather than missing text.
//----------------------------------------------------------------------

loadStrings = function(path)
	"Read a strings file (see above) and return a map from key to text.  " +
	"Stops the program with a message if the file is missing or malformed."
	if not file.exists(path) then
		print "Can't find strings file: " + path
		exit
	end if
	lines = file.readLines(path)
	result = {}
	key = null
	lineNum = 0
	for line in lines + [""]
		lineNum += 1
		line = line.trim
		if not line then
			key = null
			continue
		end if
		if key == null then
			if line[0] == "#" then continue
			colon = line.indexOf(":")
			if colon == null or colon == 0 or line[:colon].indexOf(" ") != null then
				print path + ", line " + lineNum + ": expected ""key: text"""
				exit
			end if
			key = line[:colon]
			if result.hasIndex(key) then
				print path + ", line " + lineNum + ": duplicate key """ + key + """"
				exit
			end if
			result[key] = line[colon+1:].trim
			continue
		end if
		text = result[key]
		if text then
			tail = text
			while tail and "'"")".indexOf(tail[-1]) != null
				tail = tail[:-1]
			end while
			if tail and ".!?".indexOf(tail[-1]) != null then text += "  " else text += " "
		end if
		result[key] = text + line
	end for
	return result
end function

aOrAn = function(s)
	if "aeiou".indexOf(s[0]) != null then return "an " + s
	return "a " + s
end function

removeValue = function(lst, val)
	idx = lst.indexOf(val)
	if idx != null then
		lst.remove idx
	else
		printWrap "Couldn't find " + val + " in " + lst
		print stackTrace
	end if
end function

//----------------------------------------------------------------------
// Command-matching utilities (for use in handleCommand methods)
//----------------------------------------------------------------------

// Match the start of a command, returning the rest as a string.
// start may be a string or a list of strings.
match = function(start, cmd)
	if not (start isa list) then start = [start]
	for s in start
		if s[-1] != " " then s = s + " "
		if cmd[:s.len] == s then return cmd[s.len:]
	end for
	return null
end function

// Match a command involving a preposition.  Return both the part
// before the preposition (but after the verb), and the part
// after the preposition, as a 2-element list.
matchPrep = function(verb, preposition, cmd)
	prepPos = cmd.indexOf(" " + preposition + " ")
	if prepPos == null then return null
	prepObj = cmd[prepPos + preposition.len + 2:]
	cmd = cmd[:prepPos]
	obj = match(verb, cmd)
	if not obj then return null
	return [obj, prepObj]
end function

//----------------------------------------------------------------------
// Directions
//----------------------------------------------------------------------

directions = ["north", "south", "east", "west", "northeast", "northwest",
  "southeast", "southwest", "up", "down"]

oppositeDir = {"north":"south", "south":"north", "east":"west", "west":"east",
  "northeast":"southwest", "southwest":"northeast",
  "northwest":"southeast", "southeast":"northwest",
  "up":"down", "down":"up", "in":"out", "out":"in"}

//----------------------------------------------------------------------
// The parser
//
// parseInput turns one line of player input into a list of simple
// commands, each a lowercase string of words separated by single spaces,
// such as "put key in robe".  It:
//   - splits the line into commands at . , ; ! ? and the words AND/THEN
//   - lets a command without a verb borrow the previous one:
//         "get key and robe" -> "get key", "get robe"
//     and lets a trailing preposition phrase apply to the whole group:
//         "put key and coin in box" -> "put key in box", "put coin in box"
//   - drops the articles "the", "a" and "an"
//   - expands abbreviations: n/s/e/w/ne/nw/se/sw/u/d for directions, and
//     x (examine), l (look), i (inventory), z (wait), g (again), q (quit)
//   - keeps "quoted text" exactly as typed, as a single word
//   - keeps unquoted speech together: "hello, Hans" -> "hello hans"
//----------------------------------------------------------------------

knownVerbs = ["get", "take", "pick", "drop", "put", "give", "toss", "look",
  "examine", "read", "inventory", "inv", "go", "walk", "run", "head",
  "exit", "leave", "enter", "open", "close", "shut", "say", "help", "quit",
  "wait", "again", "unlock", "lock", "use", "search", "dig", "rummage",
  "hello", "hi"] + directions

// verbs that make no sense without an object (so we ask "Get what?")
transitiveVerbs = ["get", "take", "pick", "drop", "put", "give", "toss",
  "examine", "read", "open", "close", "shut", "unlock", "lock", "use"]

// two-word verbs, which a command without a verb borrows as a whole
multiWordVerbs = ["pick up", "put down", "look at", "look in",
  "look inside", "look under", "look through", "turn on", "turn off",
  "put out", "dig in", "dig through", "rummage in", "rummage through",
  "search through"]

prepositions = ["in", "into", "inside", "on", "onto", "to", "from", "with",
  "at", "under", "behind"]

articles = ["the", "a", "an"]

// verbs whose command takes in following verbless segments, so that
// "hello, Hans" stays one thing to say
speechVerbs = ["say", "hello", "hi"]

verbAbbrevs = {"x":"examine", "l":"look", "i":"inventory", "z":"wait",
  "g":"again", "q":"quit"}

dirAbbrevs = {"n":"north", "s":"south", "e":"east", "w":"west",
  "ne":"northeast", "nw":"northwest", "se":"southeast", "sw":"southwest",
  "u":"up", "d":"down"}

addVerbs = function(verbList, transitive=false)
	"Tell the parser about more verbs (first words of commands)."
	if not (verbList isa list) then verbList = [verbList]
	for v in verbList
		if knownVerbs.indexOf(v) == null then knownVerbs.push v
		if transitive and transitiveVerbs.indexOf(v) == null then transitiveVerbs.push v
	end for
end function

isVerb = function(word)
	return knownVerbs.indexOf(word) != null
end function

isQuoted = function(word)
	return word and word[0] == """"
end function

// Return the verb phrase (one or two words) at the start of a word list.
verbPhrase = function(words)
	if words.len > 1 and multiWordVerbs.indexOf(words[0] + " " + words[1]) != null then
		return words[:2]
	end if
	return words[:1]
end function

// Return the preposition phrase of a command (e.g. " in box"), or "".
prepTail = function(cmd)
	words = cmd.split
	start = verbPhrase(words).len
	for i in range(start, words.len - 1, 1)
		if prepositions.indexOf(words[i]) != null then return " " + words[i:].join
	end for
	return ""
end function

// Split a line into segments (lists of words).
splitSegments = function(line)
	segments = []
	words = []
	word = ""
	inQuote = false
	for c in line + " "
		if inQuote then
			word += c
			if c == """" then inQuote = false
			continue
		end if
		if c == """" then
			word += c
			inQuote = true
		else if c == " " or c == char(9) or ".,;!?".indexOf(c) != null then
			if word == "and" or word == "then" then
				segments.push words
				words = []
			else if word and articles.indexOf(word) == null then
				words.push word
			end if
			word = ""
			if c != " " and c != char(9) then
				segments.push words
				words = []
			end if
		else
			word += c.lower
		end if
	end for
	if inQuote and word then words.push word + """"   // close a dangling quote
	segments.push words
	result = []
	for seg in segments
		if seg then result.push seg
	end for
	return result
end function

parseInput = function(line)
	"Turn one line of input into a list of simple command strings."
	cmds = []
	verb = null    // verb phrase (list of words) of the current group
	group = []     // indexes into cmds of the current group
	for seg in splitSegments(line)
		// expand abbreviations
		if verbAbbrevs.hasIndex(seg[0]) then seg[0] = verbAbbrevs[seg[0]]
		for i in seg.indexes
			if dirAbbrevs.hasIndex(seg[i]) then seg[i] = dirAbbrevs[seg[i]]
		end for
		// answer to a "Get what?" question?
		if not cmds and state.pendingVerb and not isVerb(seg[0]) then
			seg = state.pendingVerb.split + seg
		end if
		if verb and speechVerbs.indexOf(verb[0]) != null and not isVerb(seg[0]) and not isQuoted(seg[0]) then
			cmds[-1] += " " + seg.join
			continue
		end if
		if isVerb(seg[0]) or isQuoted(seg[0]) or verb == null then
			verb = verbPhrase(seg)
			group = [cmds.len]
		else
			seg = verb + seg
			group.push cmds.len
		end if
		cmds.push seg.join
		// share a trailing preposition phrase with the rest of the group
		tail = prepTail(cmds[-1])
		if group.len > 1 and tail then
			for i in group[:-1]
				if not prepTail(cmds[i]) then cmds[i] += tail
			end for
		end if
	end for
	state.pendingVerb = null
	return cmds
end function

//----------------------------------------------------------------------
// Base class: Object
//----------------------------------------------------------------------
Object = {}
Object.location = null
Object.contents = []
Object.name = "Object"
Object.altNames = []
Object.desc = "You see a nondescript object."
Object.salient = true     // whether it's listed in room descriptions

Object.isCalled = function(s)
	if self.name == s then return true
	if self.altNames.indexOf(s) != null then return true
	return false
end function

Object.fullName = function
	return self.name
end function

Object.matches = function(verb, cmd)
	// Return whether cmd is verb followed by one of our names.
	// (If so, we become "it" for the next command.)
	objStr = match(verb, cmd)
	if objStr == null or not self.isCalled(objStr) then return false
	state.it = objStr
	return true
end function

Object.splitItem = function(s)
	// This is a special function used with countable things.
	// It gives them a chance to split into a separate item
	// with a different count.
	return null
end function

Object.contentNamed = function(s)
	for item in self.contents
		part = item.splitItem(s)
		if part != null then return part
		if item.isCalled(s) then return item
	end for
	return null
end function

Object.descInRoom = function
	// Return the sentence describing this object in a room (or null).
	return "You see " + self.fullName + " here."
end function

Object.describe = function
	printWrap self.desc
	self.listContents("The " + self.name + " contains:")
end function

Object.moveTo = function(location)
	oldLoc = self.location
	if oldLoc != null then removeValue oldLoc.contents, self
	self.location = location
	if location == null then return
	// Note how we don't use location.contents.push here, because we don't
	// want to accidentally share lists among multiple objects.
	location.contents = location.contents + [self]
end function

Object.listContents = function(headerMsg, emptyMsg)
	shown = false
	for item in self.contents
		if not item.salient then continue
		if headerMsg then
			printWrap headerMsg
			headerMsg = ""
		end if
		printWrap "   - " + item.fullName
		shown = true
	end for
	if not shown then printIfNonEmpty emptyMsg
end function

// Merge any countable things of the same kind (e.g. after one was split
// off for examination), here and in everything we contain.
Object.tidy = function
	i = 0
	while i < self.contents.len
		a = self.contents[i]
		if a isa CountableThing then
			j = i + 1
			while j < self.contents.len
				b = self.contents[j]
				if b isa CountableThing and b.name == a.name then
					a.count += b.count
					self.contents.remove j
					b.location = null
				else
					j += 1
				end if
			end while
		end if
		a.tidy
		i += 1
	end while
end function

Object.handleCommand = function(cmd, pass)
	// We're given two opportunities to handle the command from the user.
	// When pass=1, handle it only if it is clearly meant for this object.
	// When pass=2, everyone else has already passed on it once, so be
	// more aggressive about handling it or reporting an error.
	// Return true if handled, false to pass.
	if self.matches(["look at", "look", "examine"], cmd) then
		self.describe
		state.it = self.name
		return true
	end if
	if self.matches(searchVerbs, cmd) then
		if not self.search then printWrap "You find nothing of interest."
		return true
	end if
	if pass == 2 then
		for item in self.contents
			if item.handleCommand(cmd, 1) then return true
		end for
	end if
	return false
end function

Object.canGet = function
	printWrap "Don't be ridiculous."
	return false
end function

Object.givesLight = function
	return false
end function

Object.contain = function(obj)
	printWrap "The " + self.name + " can't contain things."
end function

// Things hidden in (or under, or among) this object, which turn up when
// the player searches it.  Use hide to put them there.
Object.hiddenThings = []

searchVerbs = ["search", "search through", "look in", "look inside",
  "look through", "dig in", "dig through", "rummage in", "rummage through"]

Object.hide = function(thing)
	"Hide thing here, out of the world until the player searches us."
	thing.moveTo null
	self.hiddenThings = self.hiddenThings + [thing]
end function

Object.search = function
	"Reveal what's hidden here (into our room) and return true, " +
	"or return false if nothing is."
	if not self.hiddenThings then return false
	room = self
	while room.location != null and not (room isa Room)
		room = room.location
	end while
	for thing in self.hiddenThings
		thing.moveTo room
		state.it = thing.name
		printWrap "You find " + thing.fullName + "!"
	end for
	self.hiddenThings = []
	return true
end function

// Called on everything in the room when the player says something.
Object.hear = function(said)
end function

// Use tool on this object ("use key on door").  Return true if that
// did something (or printed why not); false means it makes no sense.
Object.useWith = function(tool)
	return false
end function

//----------------------------------------------------------------------
Room = new Object
Room.name = "Room"
Room.desc = "You are in a nondescript room."
Room.dark = false          // if true, the room needs a light source
Room.darkDesc = function
	return self.desc
end function
Room.visited = false

Room.isLit = function
	// We can see if the room is not dark, or something here (or carried,
	// or one level inside either of those) gives light.
	if not self.dark then return true
	for item in self.contents + Player.contents
		if item.givesLight then return true
		for sub in item.contents
			if sub.givesLight then return true
		end for
	end for
	return false
end function

Room.handleCommand = function(cmd, pass)
	if cmd == "look" or cmd == "look around" then
		look true
		return true
	end if
	if ["search", "search room", "search here", "search around"].indexOf(cmd) != null then
		if not self.search then printWrap "You find nothing of interest."
		return true
	end if
	return false
end function

// Searching a room searches everything in it, too.
Room.search = function
	found = super.search
	for item in self.contents[:]
		if item != Player and item.search then found = true
	end for
	return found
end function

//----------------------------------------------------------------------
Exit = new Object
Exit.name = "Exit"		// typically, direction
Exit.type = "door"		// passage, exit, door, archway, etc.
Exit.desc = "It looks like an ordinary exit."
Exit.open = true
Exit.dest = null	// destination: Room this exit leads to
Exit.salient = false	// rooms usually describe their exits themselves
Exit.autoOpen = true	// going through it when closed tries to open it first
Exit.closeable = true	// false for a path or opening, with nothing to open or close

Exit.fullName = function
	if self.name == "up" or self.name == "down" then return self.type + " leading " + self.name
	return self.type + " to the " + self.name
end function

Exit.descInRoom = function
	if self.open then
		return "There is an open " + self.fullName + "."
	else
		return "The " + self.fullName + " is closed."
	end if
end function

Exit.locked = false
Exit.key = null     // the Thing that locks and unlocks this exit, if any
Exit.twin = null    // the exit on the other side (kept open/locked alike)

// An exit answers to its direction, its altNames, its type (e.g. "heavy
// wooden door") and the last word of its type ("door"), and to any of
// those after its direction ("west door").
Exit.isCalled = function(s)
	if super.isCalled(s) then return true
	if s == self.type or s == self.type.split[-1] then return true
	rest = match(self.name, s)
	if rest == null then return false
	return self.isCalled(rest) and rest != self.name
end function

// Would this verb ("open", "close", "lock", "unlock") change anything?
Exit.wouldChange = function(verb)
	if verb == "open" then return not self.open
	if verb == "close" or verb == "shut" then return self.open
	if verb == "lock" then return not self.locked
	if verb == "unlock" then return self.locked
	return true
end function

// When several exits here share the name in cmd, prefer one for which
// the verb would change something ("open door" opens the closed one).
Exit.defersTo = function(verb, objStr)
	if self.wouldChange(verb) then return null
	for item in self.location.contents
		if item != self and item isa Exit and item.isCalled(objStr) and item.wouldChange(verb) then return item
	end for
	return null
end function

Exit.setOpen = function(isOpen)
	self.open = isOpen
	if self.twin then self.twin.open = isOpen
end function

Exit.setLocked = function(isLocked)
	self.locked = isLocked
	if self.twin then self.twin.locked = isLocked
end function

Exit.handleCommand = function(cmd, pass)
	words = cmd.split
	if words.len > 1 and self.defersTo(words[0], cmd[words[0].len+1:].split(" with ")[0]) then return false
	if self.isCalled(cmd) or self.matches(["go", "walk", "run", "exit", "head", "leave", "enter"], cmd) then
		self.invoke
		return true
	end if
	if self.matches("open", cmd) then
		if self.closeable then self.openDoor else printWrap "There's nothing there to open."
		return true
	end if
	if self.matches(["close", "shut"], cmd) then
		if self.closeable then self.closeDoor else printWrap "There's nothing there to close."
		return true
	end if
	for verb in ["unlock", "lock"]
		objs = matchPrep(verb, "with", cmd)
		if objs and self.isCalled(objs[0]) then
			state.it = objs[0]
			tool = Player.findObj(objs[1], true)
			if not tool then
				printWrap "You don't have any " + objs[1] + "."
			else
				self.useKey verb, tool
			end if
			return true
		end if
		if self.matches(verb, cmd) then
			if self.locked == (verb == "lock") then
				self.useKey verb, null    // (reports that it's already so)
			else if self.key and self.key.location == Player then
				printWrap "(with " + self.key.fullName + ")"
				self.useKey verb, self.key
			else
				printWrap "You don't have the key."
			end if
			return true
		end if
	end for
	return super.handleCommand(cmd, pass)
end function

Exit.useKey = function(verb, tool)
	if verb == "unlock" and not self.locked then
		printWrap "The " + self.fullName + " isn't locked."
	else if verb == "lock" and self.locked then
		printWrap "The " + self.fullName + " is already locked."
	else if self.key == null or tool != self.key then
		printWrap "That doesn't fit the lock."
	else if tool.location != Player then
		printWrap "You aren't holding " + tool.fullName + "."
	else if verb == "lock" and self.open then
		printWrap "You'll have to close it first."
	else
		self.setLocked (verb == "lock")
		printWrap "You " + verb + " the " + self.fullName + "."
	end if
end function

// "use key on door": unlock it with the key (if it has a lock at all).
Exit.useWith = function(tool)
	if self.key == null then return false
	self.useKey "unlock", tool
	return true
end function

Exit.openDoor = function
	if self.open then
		printWrap "The " + self.fullName + " is already open."
	else if self.locked then
		printWrap "The " + self.fullName + " is locked."
	else
		self.setOpen true
		printWrap "You open the " + self.fullName + "."
	end if
end function
Exit.closeDoor = function
	if not self.open then
		printWrap "The " + self.fullName + " is already closed."
	else
		self.setOpen false
		printWrap "You close the " + self.fullName + "."
	end if
end function

Exit.successMsg = ""

Exit.failureMsg = function
	if self.locked then return "The " + self.fullName + " is locked."
	return "The " + self.fullName + " is closed."
end function

Exit.invoke = function
	if not self.open and not self.locked and self.autoOpen then
		self.openDoor
		if not self.open then return
	end if
	if self.open and self.dest != null then
		printIfNonEmpty self.successMsg
		state.lastExit = self
		Player.moveTo self.dest
		look
	else
		printIfNonEmpty self.failureMsg
	end if
end function

// Make a plain, one-way exit (a path or opening; nothing to open or
// close) from room in direction dir to dest.  dir may be abbreviated.
Exit.oneWay = function(room, dir, dest)
	ex = new self
	ex.name = dirAbbrevs.get(dir, dir)
	ex.type = "way"
	ex.desc = "You'd have to go " + ex.name + " to see more."
	ex.closeable = false
	ex.dest = dest
	ex.moveTo room
	return ex
end function

// Make a pair of exits between two rooms.  name2 defaults to the
// opposite direction of name1.  Returns [exit1, exit2].
Exit.connect = function(room1, name1, room2, name2)
	exit1 = new self
	exit1.moveTo room1
	exit1.dest = room2
	exit1.name = name1

	exit2 = new self
	exit2.moveTo room2
	exit2.dest = room1
	if name2 == null and oppositeDir.hasIndex(name1) then name2 = oppositeDir[name1]
	if name2 then exit2.name = name2 else exit2.name = name1
	exit1.twin = exit2
	exit2.twin = exit1

	return [exit1, exit2]
end function

//----------------------------------------------------------------------
Thing = new Object
Thing.name = "Thing"
Thing.desc = "You see a nondescript thing."
Thing.a = function
	// The article used before the name: "a", "an", "some", "the", etc.
	if "aeiou".indexOf(self.name[0]) != null then return "an"
	return "a"
end function
Thing.fullName = function
	return self.a + " " + self.name
end function
Thing.size = 1
Thing.canGet = function
	if self.size > 10 then
		printWrap "The "+ self.name + " is much too large to pick up."
		return false
	end if
	return true
end function

//----------------------------------------------------------------------
CountableThing = new Thing
CountableThing.name = "Countable"

CountableThing.pluralName = function
	return self.name + "s"
end function

CountableThing.count = 1

CountableThing.fullName = function
	if self.count == 1 then return aOrAn(self.name)
	return self.count + " " + self.pluralName
end function

CountableThing.singleDesc = "You see #FULLNAME#."
CountableThing.pluralDesc = "You see #FULLNAME#."

CountableThing.desc = function
	if self.count == 1 then return self.singleDesc.replace("#FULLNAME#", self.fullName)
	return self.pluralDesc.replace("#FULLNAME#", self.fullName)
end function

CountableThing.descInRoom = function
	return "You see " + self.fullName + " here."
end function

numberWordToVal = {"one":1, "two":2, "three":3, "four":4, "five":5,
  "six":6, "seven":7, "eight":8, "nine":9, "ten":10}

// Return the number at the start of a phrase like "two coins" or
// "3 coins", or null if it doesn't start with one.
leadingCount = function(s)
	word = s.split[0]
	if numberWordToVal.hasIndex(word) then return numberWordToVal[word]
	if val(word) > 0 and str(val(word)) == word then return val(word)
	return null
end function

// Answers to its name, its plural (if more than one), and either of
// those after a count no bigger than ours ("two coins").
CountableThing.isCalled = function(s)
	if super.isCalled(s) then return true
	if self.count > 1 and s[-1] == "s" and super.isCalled(s[:-1]) then return true
	n = leadingCount(s)
	if n == null or n > self.count or s.indexOf(" ") == null then return false
	rest = s[s.indexOf(" ")+1:]
	if super.isCalled(rest) then return true
	return n > 1 and rest[-1] == "s" and super.isCalled(rest[:-1])
end function

CountableThing.splitItem = function(s)
	count = leadingCount(s)
	if not count or count > self.count or not self.isCalled(s) then return null
	if count == self.count then return self
	// Split off the requested number into a new item, here beside us.
	// (Object.tidy merges any leftover split-offs at the end of the turn.)
	noob = self + {}   // (makes a shallow copy of self)
	noob.count = count
	self.count -= count
	noob.location.contents.push noob
	return noob
end function

CountableThing.moveTo = function(location)
	oldLoc = self.location
	if oldLoc != null then
		self.location = null
		removeValue oldLoc.contents, self
	end if
	self.location = null
	if location == null then return
	// combine with an existing item of the same type, if possible
	for item in location.contents
		if item isa CountableThing and item.name == self.name then
			item.count += self.count
			return
		end if
	end for
	// ...failing that, just move in the standard way
	super.moveTo location
end function

//----------------------------------------------------------------------
Liquid = new Thing
Liquid.name = "Liquid"
Liquid.desc = "You see some nondescript liquid."
Liquid.a = "some"
Liquid.canGet = function
	printWrap "You try to pick up " + self.fullName + ", but it just falls through your fingers."
	return false
end function

//----------------------------------------------------------------------
Container = new Thing
Container.capacity = 100   // largest total size of things it can hold

Container.handleCommand = function(cmd, pass)
	if self.matches(["look in", "look inside"], cmd) then
		if self.contents then
			printWrap "It looks like the " + self.name + " contains:"
			for item in self.contents
				printWrap "   - " + item.fullName
			end for
		else
			printWrap "The " + self.name + " is empty."
		end if
		state.it = self.name
		return true
	end if
	return super.handleCommand(cmd, pass)
end function

Container.contentsSize = function
	total = 0
	for item in self.contents
		total += item.size
	end for
	return total
end function

Container.contain = function(obj)
	if obj == self then
		printWrap "You can't put the " + self.name + " inside itself."
		return
	end if
	if self.contentsSize + obj.size > self.capacity then
		printWrap "The " + obj.name + " won't fit in the " + self.name + "."
		return
	end if
	obj.moveTo self
	printWrap "You put " + obj.fullName + " into " + self.fullName + "."
end function

//----------------------------------------------------------------------
Player = new Thing
Player.name = "yourself"
Player.altNames = ["me", "myself"]
Player.desc = "You see yourself."
Player.descInRoom = null
Player.salient = false

Player.findObj = function(objStr, inventoryFirst=false)
	if objStr == null then return null

	if inventoryFirst then
		// Check the player's inventory, including one level deeper
		item = Player.contentNamed(objStr)
		if item != null then return item
		for item in Player.contents
			subitem = item.contentNamed(objStr)
			if subitem != null then return subitem
		end for
	end if

	// Check the room
	item = Player.location.contentNamed(objStr)
	if item != null then return item

	// Check the player's inventory (if we haven't already)
	if not inventoryFirst then
		item = Player.contentNamed(objStr)
		if item != null then return item
	end if

	// Check things contained one level deeper
	for item in Player.location.contents + Player.contents * (not inventoryFirst)
		subitem = item.contentNamed(objStr)
		if subitem != null then return subitem
	end for
	return null
end function

// Find all the objects meant by a phrase, which may be "all" or
// "everything" (every salient thing in scope), "all <name>" (every
// thing in scope with that name), or just a name.  scope is a list
// of places to look.  Returns a list (possibly empty).
Player.findAll = function(objStr, scope)
	if objStr == "all" or objStr == "everything" then
		result = []
		for place in scope
			for item in place.contents
				if item.salient and item != Player and not (item isa Exit) then result.push item
			end for
		end for
		return result
	end if
	name = match("all", objStr)
	if name == null then return null   // not an "all" phrase
	singular = name
	if name[-1] == "s" then singular = name[:-1]
	result = []
	for place in scope
		for item in place.contents
			if item.isCalled(name) or item.isCalled(singular) then result.push item
		end for
	end for
	return result
end function

// Apply an action ("get", "drop" or "put") to each object, prefixing
// the item name when there is more than one.
Player.forEach = function(items, action, container)
	if not items then
		printWrap "There's nothing like that here."
		return true
	end if
	for item in items
		if items.len > 1 then state.prefix = item.fullName + ": "
		if action == "get" then
			self.get item
		else if action == "drop" then
			self.drop item
		else
			self.put item, container
		end if
	end for
	return true
end function

Player.handleCommand = function(cmd, pass)
	if cmd == "inventory" or cmd == "inv" then
		self.listContents "You are carrying:", "You are empty-handed."
		return true
	end if

	if cmd == "help" then
		self.printHelp
		return true
	end if

	if cmd == "quit" then
		printWrap "Quitting game."
		state.done = true
		return true
	end if

	if cmd == "wait" then
		printWrap "Time passes."
		return true
	end if

	said = match("say", cmd)
	if said == null and ["hello", "hi"].indexOf(cmd.split[0]) != null then said = cmd
	if said != null then
		if isQuoted(said) then said = said[1:]
		if said and said[-1] == """" then said = said[:-1]
		printWrap "You say, """ + said + """"
		for item in self.location.contents[:]
			if item != self then item.hear said
		end for
		return true
	end if

	for prep in ["on", "with"]
		objStrs = matchPrep("use", prep, cmd)
		if not objStrs then continue
		tool = self.findObj(objStrs[0], true)
		if tool and tool.location != self and (tool.location == null or tool.location.location != self) then tool = null
		if not tool then
			printWrap "You don't have any " + objStrs[0] + "."
			return true
		end if
		target = self.findObj(objStrs[1])
		if not target then
			printWrap "You don't see any " + objStrs[1] + " here."
			return true
		end if
		state.it = objStrs[1]
		if not target.useWith(tool) then
			targetName = target.fullName
			if target isa Exit then targetName = "the " + targetName
			printWrap "You can't see how to use " + tool.fullName + " on " + targetName + "."
		end if
		return true
	end for

	getVerbs = ["get", "pick up", "take"]
	objStrs = matchPrep(getVerbs, "from", cmd)
	if objStrs then
		container = self.findObj(objStrs[1])
		if not container then
			printWrap "You don't see any " + objStrs[1] + " here."
			return true
		end if
		items = self.findAll(objStrs[0], [container])
		if items != null then return self.forEach(items, "get")
		item = container.contentNamed(objStrs[0])
		if not item then
			printWrap "The " + container.name + " doesn't seem to contain any " + objStrs[0] + "."
			return true
		end if
		state.it = item.name
		return self.get(item)
	end if

	objStr = match(getVerbs, cmd)
	if objStr != null then
		items = self.findAll(objStr, [self.location])
		if items != null then return self.forEach(items, "get")
		obj = self.findObj(objStr)
		if obj then
			state.it = obj.name
			return self.get(obj)
		end if
	end if

	for vp in [["put", "in"], ["put", "into"], ["put", "inside"], ["give", "to"]]
		objStrs = matchPrep(vp[0], vp[1], cmd)
		if not objStrs then continue
		container = self.findObj(objStrs[1], true)
		if not container then break
		items = self.findAll(objStrs[0], [self])
		if items != null then
			if container.location == self then removeValue items, container
			return self.forEach(items, "put", container)
		end if
		obj = self.findObj(objStrs[0], true)
		if not obj then break
		state.it = obj.name
		return self.put(obj, container)
	end for

	objStr = match(["drop", "put down", "toss"], cmd)
	if objStr != null then
		items = self.findAll(objStr, [self])
		if items != null then return self.forEach(items, "drop")
		obj = self.findObj(objStr, true)
		if obj then
			state.it = obj.name
			return self.drop(obj)
		end if
	end if

	return super.handleCommand(cmd, pass)
end function

Player.get = function(obj)
	if obj.location == Player then
		printWrap "You're already holding the " + obj.name + "."
		return true
	end if
	if not obj.canGet then return true
	obj.moveTo Player
	printWrap "You get " + obj.fullName + "."
	return true
end function

Player.drop = function(obj)
	if obj.location != Player and (obj.location == null or obj.location.location != Player) then
		printWrap "You're not holding the " + obj.name + "."
		return true
	end if
	obj.moveTo Player.location
	printWrap "You drop " + obj.fullName + "."
	return true
end function

Player.put = function(obj, container)
	if obj.location == container then
		printWrap "The " + obj.name + " is already in " + container.fullName + "."
		return true
	end if
	if obj.location != self and not obj.canGet then return true
	container.contain obj
	return true
end function

Player.canGet = function
	printWrap "You can't get yourself.  Except in a metaphorical sense."
	return false
end function

Player.printHelp = function
	printWrap "Enter commands in simple English, generally of the form:"
	print
	print "   <verb> <object> <preposition> <object>"
	print
	print "where all parts except for <verb> are optional.  Examples:"
	print
	print "   go north (or just north, or even just n)"
	print "   open jar"
	print "   put cat in box"
	print "   get sword from rack"
	print "   get key and lamp, then go north"
	print
	print "Try things and experiment!  That's part of the fun."
	print
	print "Common commands:"
	print "   inventory (or inv or i) -- view inventory"
	print "   n, s, e, w, ne, nw, se, sw, u, d -- move in that direction"
	print "   look (or l) -- look around the room"
	print "   look widget (or x widget) -- examine an object called ""widget"""
	print "   get all, drop all -- take or drop everything you can"
	print "   again (or g) -- repeat your last command"
	print "   quit -- quit the game"
end function

//----------------------------------------------------------------------
// Command helper functions
//----------------------------------------------------------------------

look = function(verbose=false)
	room = Player.location
	print room.name
	lit = room.isLit
	if verbose or not room.visited or not lit then
		if lit then printWrap room.desc else printWrap room.darkDesc
	end if
	if lit then
		for item in room.contents
			if not item.salient then continue
			printIfNonEmpty item.descInRoom
		end for
	end if
	room.visited = true
end function

addDaemon = function(obj)
	"Add an object whose tick method should be called after every turn."
	if daemons.indexOf(obj) == null then daemons.push obj
end function

removeDaemon = function(obj)
	idx = daemons.indexOf(obj)
	if idx != null then daemons.remove idx
end function

//----------------------------------------------------------------------
// Command dispatch
//----------------------------------------------------------------------

// Offer a (parsed) command to everything that might handle it.
// Return true if something did.
dispatch = function(cmd)
	room = Player.location
	for pass in range(1,2)
		// try all the objects in the room (except the player)
		for item in room.contents
			if item == Player then continue
			if item.handleCommand(cmd, pass) then return true
		end for
		// try objects in the inventory
		for item in Player.contents
			if item.handleCommand(cmd, pass) then return true
		end for
		// try the room itself
		if room.handleCommand(cmd, pass) then return true
		// try the player
		if Player.handleCommand(cmd, pass) then return true
	end for
	return false
end function

// Report why nothing could handle a command (and log it).
reportFailure = function(cmd)
	msg = failureMessage(cmd)
	printWrap msg
	logEntry "FAILED", cmd, msg
end function

// Return the message explaining why nothing could handle a command.
failureMessage = function(cmd)
	words = cmd.split
	if words.len == 1 and transitiveVerbs.indexOf(cmd) != null then
		state.pendingVerb = cmd
		return cmd[0].upper + cmd[1:] + " what?"
	end if
	if directions.indexOf(cmd) != null or (words[0] == "go" and words.len > 1) then
		return "You can't go that way."
	end if
	if words[0] == "use" and prepTail(cmd) == "" then
		state.pendingVerb = cmd + " on"
		return "Use " + cmd[4:] + " on what?"
	end if
	for vp in [["put", "in"], ["put", "into"], ["give", "to"]]
		objs = matchPrep(vp[0], vp[1], cmd)
		if not objs then continue
		if not Player.findObj(objs[0]) then return "I don't know what " + objs[0] + " you mean."
		return "I don't know what " + objs[1] + " you mean."
	end for
	if not isVerb(words[0]) and not isQuoted(words[0]) then
		return "I don't know the word """ + words[0] + """."
	end if
	// a known verb and an object: is the object here at all?
	verb = verbPhrase(words).join
	tail = prepTail(cmd)
	objStr = cmd[verb.len:cmd.len - tail.len].trim
	if objStr then
		if not Player.findObj(objStr) then return "You don't see any " + objStr + " here."
		return "That's not something you can " + verb + "."
	end if
	return "I don't understand that."
end function

// Execute one parsed command.  Return true if it was understood.
execute = function(cmd)
	if cmd == "again" then
		if not state.lastCommand then
			printWrap "There's nothing to repeat."
			return false
		end if
		cmd = state.lastCommand
	else
		state.lastCommand = cmd
	end if

	// substitute "it" for the last object referred to
	words = cmd.split
	idx = words.indexOf("it")
	if idx != null then
		if not state.it then
			printWrap "I don't know what you mean by ""it""."
			return false
		end if
		words[idx] = state.it
		cmd = words.join
	end if

	state.lastExit = null
	if not dispatch(cmd) then
		reportFailure cmd
		return false
	end if

	// end of turn
	Player.location.tidy
	state.turns += 1
	for d in daemons[:]
		d.tick
	end for
	return true
end function

// Handle one line of input from the player.  A line starting with "*" is
// a playtester's comment: it goes in the log, and no time passes.
handleInput = function(line)
	note = line.trim
	if note and note[0] == "*" then
		note = note[1:].trim
		if not note then return
		logEntry "NOTE", state.lastCommand, note
		if state.logPath then printWrap "Noted." else printWrap "(Comment ignored.)"
		return
	end if
	for cmd in parseInput(line)
		if not execute(cmd) then break
		if state.done then break
	end for
end function

//----------------------------------------------------------------------
// Main loop
//----------------------------------------------------------------------

run = function
	look
	while not state.done
		print
		line = input(state.prompt)
		if line == null then break
		handleInput line
	end while
end function

// Copy all of this module's names into the global namespace, so that a
// game can say Room instead of textAdventure.Room.
useGlobals = function
	for k in outer.indexes
		globals[k] = @outer[k]
	end for
end function

if locals == globals then
	print "textAdventure.ms is a library.  Run game.ms or gargoyle.ms instead."
end if
