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
state.score = 0           // points scored so far (see awardPoints)
state.maxScore = null     // points possible, if the game sets it
state.lastAward = 0       // the most recent award: how many points...
state.lastAwardFor = ""   // ...and what for, e.g. "finding Nilrem"
state.lastAwardTurn = 0   // ...and when (or 0, the beginning of the game)
state.lastTipTurn = 0     // when we last suggested HELP (see helpTip)
state.commandCounts = {}  // verb -> times used (see countCommand)
state.dead = false        // set by die; the main loop then offers restore etc.
state.won = false         // set by win: as dead, but without the death messages
state.departed = null     // who last walked away from the player (see Character.walkTo)
state.dropRest = false    // set true to ignore the rest of the input line
state.deathBanner = ["      *** You have died ***"]   // printed on death
state.deathSummary = "You scored {score} out of {max} points, in {turns} turns."
state.saveDir = env.get("TA_SAVEDIR", ".")   // where saved games go (see setSaveDir)
state.lastSave = null     // name of the game last saved or restored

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
//   - drops the articles "the", "a" and "an" (but not from things you say)
//   - expands abbreviations: n/s/e/w/ne/nw/se/sw/u/d for directions, and
//     x (examine), l (look), i (inventory), z (wait), g (again), q (quit)
//   - keeps "quoted text" exactly as typed, as a single word
//   - keeps unquoted speech together: "hello, Hans" -> "hello hans"
//   - turns an order to someone into "tell":
//         "Hans, wait here" -> "tell hans to wait here"
//----------------------------------------------------------------------

knownVerbs = ["get", "take", "pick", "drop", "put", "give", "toss", "look",
  "examine", "read", "inventory", "inv", "go", "walk", "run", "head",
  "exit", "leave", "enter", "open", "close", "shut", "say", "help", "quit",
  "wait", "again", "unlock", "lock", "use", "search", "dig", "rummage",
  "hello", "hi", "talk", "speak", "chat", "buy", "purchase", "sell", "exits",
  "list", "show", "check", "view", "score", "wear", "don", "remove", "doff",
  "save", "restore", "load", "restart", "ask", "tell", "goals", "goal", "flee",
  "greet", "order", "follow", "yes", "no", "hand", "offer", "pay", "donate",
  "shout", "yell", "holler", "scream", "call", "trade", "swap", "barter",
  "exchange", "out"] + directions

// verbs that make no sense without an object (so we ask "Get what?")
transitiveVerbs = ["get", "take", "pick", "drop", "put", "give", "toss",
  "examine", "read", "open", "close", "shut", "unlock", "lock", "use",
  "buy", "purchase", "order", "sell", "wear", "don", "remove", "doff",
  "follow", "hand", "offer"]

// Names with an "and" in them, which would otherwise be split in two:
// what the player types (in lowercase), and the name to use instead.
// A game adds its own: phraseNames["sticks and weeds"] = "sticks".
phraseNames = {}

// two-word verbs, which a command without a verb borrows as a whole
multiWordVerbs = ["pick up", "put down", "look at", "look in",
  "look inside", "look under", "look behind", "look through", "turn on", "turn off",
  "put out", "dig in", "dig through", "rummage in", "rummage through",
  "search through", "talk to", "talk with", "speak to", "speak with",
  "chat with", "put on", "take off"]

prepositions = ["in", "into", "inside", "on", "onto", "to", "from", "with",
  "at", "under", "behind", "against", "across", "over"]

articles = ["the", "a", "an"]

// Lowercase words of s with punctuation and articles dropped, joined
// by single spaces: "Frippin on the jim-jam!" -> "frippin on jimjam".
plainWords = function(s)
	result = []
	for w in s.lower.replace("'", "").split
		w2 = ""
		for c in w
			if "abcdefghijklmnopqrstuvwxyz0123456789".indexOf(c) != null then w2 += c
		end for
		if w2 and articles.indexOf(w2) == null then result.push w2
	end for
	return result.join
end function

// plainWords(s), with a plural "s" taken off the end of each word.
singularWords = function(s)
	result = []
	for w in plainWords(s).split
		if w.len > 3 and w[-1] == "s" and w[-2] != "s" then w = w[:-1]
		result.push w
	end for
	return result.join
end function

// verbs whose command takes in following verbless segments, so that
// "hello, Hans" stays one thing to say
speechVerbs = ["say", "hello", "hi", "shout", "yell", "holler", "scream", "call"]
shoutVerbs = ["shout", "yell", "holler", "scream", "call"]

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
	quoted = false   // has this segment any quoted text?
	for c in line + " "
		if inQuote then
			word += c
			if c == """" then inQuote = false
			continue
		end if
		if c == """" then
			word += c
			inQuote = true
			quoted = true
		else if c == " " or c == char(9) or ".,;!?".indexOf(c) != null then
			if word == "and" or word == "then" then
				segments.push words
				words = []
				quoted = false
			else if word and (articles.indexOf(word) == null or
			  (words and (speechVerbs.indexOf(words[0]) != null or
			  ["save", "restore", "load"].indexOf(words[0]) != null))) then
				words.push word
			end if
			word = ""
			if c == "," and not quoted and words.len > 1 and speechVerbs.indexOf(words[0]) != null then
				// "shout look, a skeleton!": it's all one thing to say
			else if c != " " and c != char(9) then
				segments.push words
				words = []
				quoted = false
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
	if line.indexOf("""") == null then
		for kv in phraseNames
			i = line.lower.indexOf(kv.key)
			if i != null then line = line[:i] + kv.value + line[i + kv.key.len:]
		end for
	end if
	cmds = []
	verb = null    // verb phrase (list of words) of the current group
	group = []     // indexes into cmds of the current group
	segs = splitSegments(line)
	if not segs then return []   // (blank, or nothing but punctuation)
	// "Hans, wait": a first segment that isn't a command names someone,
	// and the next one is an order to them
	first = segs[0][0]
	if segs.len > 1 and not state.pendingVerb and not isVerb(first) and
	  not isQuoted(first) and not verbAbbrevs.hasIndex(first) and
	  not dirAbbrevs.hasIndex(first) then
		order = segs[1]
		if verbAbbrevs.hasIndex(order[0]) then order[0] = verbAbbrevs[order[0]]
		segs[1] = ["tell"] + segs[0] + ["to"] + order
		segs = segs[1:]
	end if
	for seg in segs
		// expand abbreviations
		if verbAbbrevs.hasIndex(seg[0]) then seg[0] = verbAbbrevs[seg[0]]
		for i in seg.indexes
			if i > 0 and speechVerbs.indexOf(seg[0]) != null then break   // ("say E = mc2")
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
Object.fixed = false      // fixed in place: "get all" leaves it alone
Object.plural = false     // a plural name ("shot glasses"): "they contain"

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

// The name to show in a list of contents (e.g. the inventory).
Object.listName = function
	return self.fullName
end function

Object.descInRoom = function
	// Return the sentence describing this object in a room (or null).
	return "You see " + self.fullName + " here."
end function

Object.describe = function
	printWrap self.desc
	self.listContents("The " + self.name + " " + self.verbS("contain") + ":")
end function

// verb agreeing with our name: "contains", or "contain" if plural
Object.verbS = function(verb)
	if self.plural then return verb
	return verb + "s"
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
		printWrap "   - " + item.listName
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
	if self.matches(["look behind", "search behind"], cmd) then
		self.lookBehind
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

Object.lookBehind = function
	printWrap "You look behind the " + self.name + ".  Nothing there but the other side of it."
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

// Called on everything in the room, and everything the player carries,
// when the player says something (except a character who answered it;
// see Player.converse).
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

// Offered every command given here (except the meta-commands, such as
// SAVE) before anything else sees it; return true if it's handled.  For
// scenes that take over the game, such as an ending.
// Called after nothing understood cmd (which takes no turn).
Room.commandFailed = function(cmd)
end function

Room.intercept = function(cmd)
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
	if isExitsCommand(cmd) then
		self.listExits
		return true
	end if
	return false
end function

// "exits", "list exits", "show exits", "examine exits", "look at exits"...
isExitsCommand = function(cmd)
	words = cmd.split
	if words[-1] != "exits" then return false
	rest = words[:-1]
	if rest and rest[-1] == "obvious" then rest = rest[:-1]
	if not rest then return true
	return ["list", "show", "check", "view", "examine", "look", "look at",
	  "look for", "show me", "what are"].indexOf(rest.join) != null
end function

// The obvious exits here, in the usual order of directions.
Room.obviousExits = function
	pairs = []   // [sort order, exit]
	for item in self.contents
		if not (item isa Exit) or not item.obvious then continue
		i = directions.indexOf(item.name)
		if i == null then i = directions.len
		pairs.push [i * 1000 + pairs.len, item]   // (keeps ties in order)
	end for
	pairs.sort 0
	result = []
	for p in pairs
		result.push p[1]
	end for
	return result
end function

// Print the obvious exits here.
Room.listExits = function
	if not self.isLit then
		printWrap "It's too dark to make out any exits."
		return
	end if
	exits = self.obviousExits
	if not exits then
		printWrap "There are no obvious exits."
		return
	end if
	names = []
	for ex in exits
		s = ex.name
		if ex.closeable and ex.locked then
			s += " (" + ex.type + ", locked)"
		else if ex.closeable and not ex.open then
			s += " (" + ex.type + ", closed)"
		end if
		names.push s
	end for
	printWrap "Obvious exits: " + names.join(", ") + "."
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
Exit.obvious = true	// listed by the "exits" command (false for a secret door)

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
	if verb == "open" then return not self.open and not self.locked
	if verb == "close" or verb == "shut" then return self.open
	if verb == "lock" then return not self.locked
	if verb == "unlock" then return self.locked
	return true
end function

// When several exits here share the name in cmd, prefer one for which
// the verb would change something ("open door" opens the closed one,
// and an unlocked one rather than a locked one).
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
		if not Player.canPass(self) then return
		printIfNonEmpty self.successMsg
		printIfNonEmpty Player.travelMsg(self)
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
	if not self.a then return self.name   // e.g. a person's name
	return self.a + " " + self.name
end function
Thing.size = 1
Thing.wearable = false   // can the player wear it?
Thing.worn = false       // is the player wearing it?
Thing.listName = function
	if self.worn then return self.fullName + " (being worn)"
	return self.fullName
end function
Thing.moveTo = function(location)
	if self.worn and location != Player then self.worn = false
	super.moveTo location
end function
// Put this on (the player holds it, and it's wearable).  Override for
// special effects, or to refuse (print why and return).
Thing.wear = function
	self.worn = true
	printWrap "Okay, you're now wearing the " + self.name + "."
end function
// Take this off.
Thing.takeOff = function
	self.worn = false
	printWrap "Okay, you're no longer wearing the " + self.name + "."
end function
Thing.describe = function
	super.describe
	if self.location isa Character and self.price != null then
		if self.price == 0 then
			printWrap "(It's free for the asking.)"
		else
			printWrap "(It's for sale, for " + moneyPhrase(self.price) + ".)"
		end if
	end if
end function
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
			printWrap "It looks like the " + self.name + " " + self.verbS("contain") + ":"
			for item in self.contents
				printWrap "   - " + item.fullName
			end for
		else
			if self.plural then printWrap "The " + self.name + " are empty." else printWrap "The " + self.name + " is empty."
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
// Money: a pile of coins (or gold pieces, or whatever the game calls
// them; set Money.name and Money.altNames).  Piles merge like any
// countable thing.  See also Player.cash, Player.pay and Player.receive.
Money = new CountableThing
Money.name = "coin"
Money.altNames = ["money", "cash"]

// Money also answers to a bare number ("give 2 to the beggar").
Money.isCalled = function(s)
	if super.isCalled(s) then return true
	n = val(s)
	return str(n) == s and n >= 1 and n <= self.count
end function

// Names that mean just one of them ("give coin to X").
Money.singulars = ["coin"]
Money.splitItem = function(s)
	if self.singulars.indexOf(s) != null then s = "1 " + s
	return super.splitItem(s)
end function

// Return how a sum of money reads: "a coin", "12 coins".
moneyPhrase = function(amount)
	m = new Money
	m.count = amount
	return m.fullName
end function

//----------------------------------------------------------------------
// Character: a person (or creature) you can talk to, give things to,
// and buy from or sell to.  Things a character holds (its contents) are
// not listed; give one a price to make it for sale.
//
// Hooks to override: talk (talked to, or addressed by name with no
// topic it knows), hear, contain (given something), sell (to the
// player), buy (from the player), noStock (asked for something it
// doesn't have), dontKnow (asked about a topic it has no answer for),
// order (told to do something: "tell X to wait", "X, wait"),
// canFollow (whether a follower goes through an exit), and the
// messages saleMsg, cantAffordMsg and refuseMsg.
//
// Conversation: addSpeech(topics, responses) gives the character
// things to say; see respondTo.
Character = new Thing
Character.name = "character"
Character.a = "the"
Character.size = 100
Character.introDesc = null  // descInRoom the first time we're seen (default: desc)
Character.seen = false
Character.buys = false      // pays for things that have a value
Character.following = false // follows the player from room to room
Character.talkMsgs = []     // replies to "talk to" (one chosen at random)
Character.speech = null     // topic -> responses (see addSpeech)

// fullName with a capital letter, to start a sentence
Character.capName = function
	s = self.fullName
	return s[0].upper + s[1:]
end function

Character.descInRoom = function
	if not self.seen then
		self.seen = true
		if self.introDesc then return self.introDesc
		return self.desc
	end if
	return self.capName + " is here."
end function

Character.describe = function
	printWrap self.desc
end function

Character.canGet = function
	printWrap "Get " + self.fullName + "???  Please try to keep absurdity to a minimum!"
	return false
end function

// Given something by the player ("give X to us").
Character.contain = function(obj)
	printWrap self.capName + " politely refuses your offer."
end function

// Whether we keep a shop (so "ask us for X", for something we haven't
// got, is about our stock even when we're sold out).
Character.shopkeeper = false

// Shown something by the player ("show X to us").  By default, offer to
// buy it, if we would, or say what we know about it.
Character.showTo = function(obj)
	if obj.value and self.buys then
		printWrap """I'd give you " + moneyPhrase(obj.value) + " for that,"" says " + self.fullName + ".  ""If you're selling."""
		return
	end if
	for name in [obj.name] + obj.altNames
		topic = self.topicIn(name)
		if topic == null then continue
		self.respondTo topic
		return
	end for
	printWrap self.capName + " isn't interested in the " + obj.name + "."
end function

// Offered obj in trade ("trade obj for wanted"; wanted may be null).
Character.barter = function(obj, wanted=null)
	if obj.value and self.buys then
		printWrap """I don't barter,"" says " + self.fullName + ".  ""But I'd buy the " + obj.name + ", if you're selling."""
	else
		printWrap self.capName + " isn't interested in a trade."
	end if
end function

// Talked to ("talk to X"; said is null), or spoken to ("say hello",
// "say 'X, ...'") with nothing in what was said that we have a topic
// for (said is what the player said).
Character.talk = function(said=null)
	if self.talkMsgs then
		printWrap self.talkMsgs[floor(rnd * self.talkMsgs.len)]
	else
		printWrap self.capName + " doesn't seem interested in conversation."
	end if
end function

// Add things to say about a topic.  topics: a string or a list of
// strings ("castle", or ["wizard", "old man"]); each is a word or
// phrase, matched as whole words.  responses: a string; a list of
// strings, said in turn, one per asking, cycling back to the first; or
// a function, called with no arguments, that returns the string (or
// prints something itself and returns null).  A list may hold
// functions too.  Topics given together share one list, so they cycle
// together.
Character.addSpeech = function(topics, responses)
	if not self.hasIndex("speech") or self.speech == null then self.speech = {}
	if not (topics isa list) then topics = [topics]
	for t in topics
		self.speech[plainWords(t)] = @responses
	end for
end function

// The topic we know that occurs in some text (whole words, ignoring
// case, punctuation and articles), or null.  The longest one wins.
Character.topicIn = function(text)
	if not self.speech then return null
	words = " " + plainWords(text) + " "
	singulars = " " + singularWords(text) + " "
	best = null
	for topic in self.speech.indexes
		if words.indexOf(" " + topic + " ") == null then continue
		if best == null or topic.len > best.len or (topic.len == best.len and topic < best) then best = topic
	end for
	if best != null then return best
	// failing that, "drinks" will do for "drink", and the other way round
	for topic in self.speech.indexes
		if singulars.indexOf(" " + singularWords(topic) + " ") == null then continue
		if best == null or topic.len > best.len or (topic.len == best.len and topic < best) then best = topic
	end for
	return best
end function

// What we say when asked about the player ("ask X about me"), unless we
// know the word as a topic: a string, or a function returning one ("" if
// it has printed the answer itself), or null for nothing to say.
Character.aboutPlayer = null
playerTopics = ["me", "myself"]   // (a game may add to these)

// Say our piece about a topic ("ask X about topic", or a topic found
// in something the player said).  Returns true if we knew the topic;
// if not, calls dontKnow and returns false.
Character.respondTo = function(topic)
	key = plainWords(topic)
	if not self.speech or not self.speech.hasIndex(key) then key = self.topicIn(topic)
	if key == null and playerTopics.indexOf(plainWords(topic)) != null then
		s = self.aboutPlayer
		if s != null then
			printIfNonEmpty s
			return true
		end if
	end if
	if key == null then
		self.dontKnow topic
		return false
	end if
	resp = @self.speech[key]
	if @resp isa list then
		item = resp.pull
		resp.push @item
		resp = @item
	end if
	if @resp isa funcRef then resp = resp()
	if resp then printWrap resp   // ("" or null: it has printed the answer itself)
	return true
end function

// Asked about a topic we have nothing to say about.
Character.dontKnow = function(topic)
	printWrap self.capName + " has nothing to say about that."
end function

// Whether some text names us (our name or one of our altNames, as
// whole words).
Character.namedIn = function(text)
	words = " " + plainWords(text) + " "
	for n in [self.name] + self.altNames
		if words.indexOf(" " + plainWords(n) + " ") != null then return true
	end for
	return false
end function

Character.handleCommand = function(cmd, pass)
	if self.matches(["talk to", "talk with", "speak to", "speak with", "chat with", "talk"], cmd) then
		self.talk
		return true
	end if
	// "hans": just our name (perhaps from "Hans, ..." with nothing after)
	if self.isCalled(cmd) then
		state.it = self.name
		printWrap "What do you want to tell " + self.fullName + "?"
		return true
	end if
	// "hans wait": our name, then an order
	words = cmd.split
	if not isVerb(words[0]) then
		for i in range(1, words.len - 1)
			if i >= words.len then break
			if not self.isCalled(words[:i].join) then continue
			state.it = self.name
			self.order words[i:].join
			return true
		end for
	end if
	return super.handleCommand(cmd, pass)
end function

// Told to do something ("tell X to wait": order is "wait").  By default
// we answer if it has a topic we know, and otherwise take no notice.
Character.order = function(order)
	if self.topicIn(order) then
		self.respondTo order
	else
		printWrap self.capName + " pays no attention."
	end if
end function

// The player wants to take something we hold.
Character.letGo = function(item)
	if item.price != null and item.price == 0 then
		self.sell item   // (it's free: just take one)
	else if item.price != null then
		printWrap """You'll have to buy that,"" " + self.fullName + " says."
	else if item.refusal then
		printWrap item.refusal
	else
		printWrap self.capName + " won't let go of it."
	end if
end function

// Asked for something ("ask X for Y") we don't sell.  Return true if
// that's a request we answer; otherwise it's taken as asking about it.
// By default, that's anything we hold which has a refusal.
Character.askedFor = function(wanted)
	item = self.contentNamed(wanted)
	if not item or item.price != null or not item.refusal then return false
	self.letGo item
	return true
end function

// Sell item (which we hold) to the player.
Character.sell = function(item)
	if item.price == null then
		printWrap self.capName + " won't part with the " + item.name + "."
	else if Player.cash < item.price then
		printWrap self.cantAffordMsg(item)
	else
		Player.pay item.price
		item.moveTo Player
		item.bought = true
		printWrap self.saleMsg(item)
	end if
end function
Character.saleMsg = function(item)
	return """Good deal,"" " + self.fullName + " says, taking your money."
end function
Character.cantAffordMsg = function(item)
	return self.capName + " sees that you can't afford it, and frowns."
end function

// The player asked to buy something (described by objStr) that we
// don't have.
Character.noStock = function(objStr)
	printWrap self.capName + " doesn't seem to have any."
end function

// Buy item from the player.
Character.buy = function(item)
	if not item.value then
		printWrap self.capName + " is not interested."
	else if not self.buys then
		printWrap self.refuseMsg(item)
	else
		item.moveTo self   // (and it's not for sale, having no price)
		Player.receive item.value
		printWrap """Good deal,"" says " + self.fullName + ", handing you " +
		  moneyPhrase(item.value) + " for it."
	end if
end function

// What we say when offered something of value we won't buy.
Character.refuseMsg = function(item)
	return self.capName + " doesn't seem to be in a buying mood."
end function

// Move to dest, printing leaveMsg if the player sees us go, and
// arriveMsg if the player sees us come.
Character.walkTo = function(dest, leaveMsg, arriveMsg)
	if self.location == Player.location then
		if leaveMsg then printWrap leaveMsg
		state.departed = {"who":self, "from":self.location, "dest":dest, "turn":state.turns}
	end if
	self.moveTo dest
	if dest == Player.location and arriveMsg then printWrap arriveMsg
end function

// A follower goes where the player went (call from tick; addDaemon it).
Character.tick = function
	if self.following then self.followPlayer
end function

Character.followPlayer = function
	if self.location == Player.location then return
	ex = state.lastExit
	if ex == null or ex.location != self.location then return
	if not self.canFollow(ex) then return
	self.moveTo Player.location
	printIfNonEmpty self.followMsg
end function

// Whether we can go through ex after the player (print why not, if not).
Character.canFollow = function(ex)
	return true
end function

Character.followMsg = function
	return self.capName + " follows you."
end function

// Prices and values: a Thing with a price can be bought from the
// Character holding it; one with a value can be sold to one who buys.
Thing.price = null
Thing.refusal = null   // what you're told if you try to take (or ask for) this from a Character
Thing.value = 0
Thing.bought = false

//----------------------------------------------------------------------
Player = new Thing
Player.name = "yourself"
Player.altNames = ["me", "myself", "self"]
Player.desc = "You see yourself."
Player.descInRoom = null
Player.describe = function
	printWrap self.desc   // (what we carry is for "inventory" to list)
end function
Player.salient = false

// The characters in the room with us.
Player.charactersHere = function
	result = []
	for item in self.location.contents
		if item isa Character and not refEquals(item, self) then result.push item
	end for
	return result
end function

// The player said something.  If it names characters here, only they
// may answer; if not, any of them may.  The first one that knows a
// topic in it answers about that topic.  If none does, the characters
// named (or, for a greeting like "hello", everyone here) are talked to.
// Then everything else in the room, and everything we carry, hears it,
// for special effects (the wind chant).
Player.converse = function(said)
	chars = self.charactersHere
	addressed = []
	for c in chars
		if c.namedIn(said) then addressed.push c
	end for
	responders = []
	listeners = addressed
	if not listeners then listeners = chars
	for c in listeners
		topic = c.topicIn(said)
		if topic == null then continue
		c.respondTo topic
		responders.push c
		break
	end for
	if not responders then
		words = plainWords(said).split
		if not addressed and (words.indexOf("hello") != null or words.indexOf("hi") != null) then
			addressed = chars
		end if
		for c in addressed
			c.talk said
			responders.push c
		end for
	end if
	for item in self.location.contents[:]
		if refEquals(item, self) then continue
		heard = true
		for c in responders
			if refEquals(c, item) then heard = false
		end for
		if heard then item.hear said
	end for
	for item in self.contents[:]
		item.hear said
	end for
end function

// "ask X about Y", "ask about Y" (with one character here), "ask X",
// "ask X Y" (when X names someone and "X Y" doesn't), "ask X to Y"
// (an order, as "tell X to Y").
Player.ask = function(rest)
	rest = rest.trim
	if rest.indexOf(" about ") == null and rest.indexOf(" to ") != null then
		self.tell rest
		return
	end if
	whoStr = rest
	topic = null
	if rest == "about" or rest.indexOf("about ") == 0 then
		whoStr = ""
		topic = rest[6:]
	else
		i = rest.indexOf(" about ")
		if i != null then
			whoStr = rest[:i]
			topic = rest[i+7:]
		end if
	end if
	if topic != null then topic = topic.trim
	if topic == null and (" " + rest).indexOf(" for ") != null then
		self.askFor rest
		return
	end if
	if whoStr and topic == null and not self.findObj(whoStr) then
		// "ask guard his name": the longest start that names someone
		words = whoStr.split
		for i in range(words.len - 1, 1, -1)
			if words.len < 2 then break
			if not self.findObj(words[:i].join) then continue
			whoStr = words[:i].join
			topic = words[i:].join
			break
		end for
	end if
	if whoStr then
		who = self.findObj(whoStr)
		if not who then
			printWrap "You don't see any " + whoStr + " here."
			return
		end if
		if not (who isa Character) then
			printWrap "You get no answer from the " + who.name + "."
			return
		end if
		state.it = who.name
	else
		chars = self.charactersHere
		if not chars then
			printWrap "There's nobody here to ask."
			return
		else if chars.len > 1 then
			printWrap "Ask whom?"
			return
		end if
		who = chars[0]
	end if
	if not topic then
		printWrap "What do you want to ask " + who.fullName + " about?"
		return
	end if
	who.respondTo topic
end function

// "ask X for Y", "ask for Y": buy it, if X sells it; otherwise, see what
// X has to say about it.
Player.askFor = function(rest)
	parts = (" " + rest).split(" for ")
	whoStr = parts[0].trim
	wanted = parts[1:].join(" for ")
	who = null
	if whoStr then
		who = self.findObj(whoStr)
		if not who then
			printWrap "You don't see any " + whoStr + " here."
			return
		end if
		if not (who isa Character) then
			printWrap "You get no answer from the " + who.name + "."
			return
		end if
	else
		chars = self.charactersHere
		for c in chars
			item = c.contentNamed(wanted)
			if who == null and item and item.price != null then who = c
		end for
		if who == null and chars.len == 1 then who = chars[0]
		if who == null then
			if chars then printWrap "Ask whom?" else printWrap "There's nobody here to ask."
			return
		end if
	end if
	item = who.contentNamed(wanted)
	if item and item.price != null then
		dispatch "buy " + item.name.lower + " from " + who.name.lower
		return
	end if
	state.it = who.name
	if who.askedFor(wanted) then return
	sells = who.shopkeeper
	for item in who.contents
		if item.price != null then sells = true
	end for
	if sells and who.topicIn(wanted) == null then who.noStock wanted else who.respondTo wanted
end function

// "show X to Y"
Player.showCommand = function(cmd)
	objs = matchPrep("show", "to", cmd)
	if not objs then return false
	obj = self.findObj(objs[0], true)
	who = self.findObj(objs[1])
	if not who then
		printWrap "You don't see any " + objs[1] + " here."
	else if not obj or not self.has(obj) then
		printWrap "You don't have any " + objs[0] + "."
	else if not (who isa Character) then
		printWrap "The " + who.name + " " + who.verbS("take") + " no notice."
	else
		state.it = obj.name
		who.showTo obj
	end if
	return true
end function

// "trade X for Y", "trade X with Z for Y", "trade X with Z"
Player.tradeCommand = function(cmd)
	rest = match(["trade", "swap", "barter", "exchange"], cmd)
	if rest == null then return false
	wanted = null
	who = null
	i = rest.indexOf(" for ")
	if i != null then
		wanted = rest[i+5:]
		rest = rest[:i]
	end if
	for prep in [" with ", " to "]
		if wanted != null and wanted.indexOf(prep) != null then
			rest += wanted[wanted.indexOf(prep):]
			wanted = wanted[:wanted.indexOf(prep)]
		end if
		i = rest.indexOf(prep)
		if i == null or who then continue
		whoStr = rest[i + prep.len:]
		rest = rest[:i]
		who = self.findObj(whoStr)
		if not (who isa Character) then
			printWrap "You don't see any " + whoStr + " here to trade with."
			return true
		end if
	end for
	obj = self.findObj(rest, true)
	if not obj or not self.has(obj) then
		printWrap "You don't have any " + rest + "."
		return true
	end if
	chars = self.charactersHere
	if who == null and wanted != null then
		for c in chars
			if who == null and c.contentNamed(wanted) then who = c
		end for
	end if
	if who == null then
		for c in chars
			if who == null and c.buys then who = c
		end for
	end if
	if who == null and chars then who = chars[0]
	if who == null then
		printWrap "There's nobody here to trade with."
		return true
	end if
	if obj isa Money and wanted != null then   // (that's just buying)
		return dispatch("buy " + wanted + " from " + who.name.lower)
	end if
	state.it = obj.name
	who.barter obj, wanted
	return true
end function

// "follow X": go after someone who has just walked away.
Player.followCommand = function(cmd)
	whoStr = match("follow", cmd)
	if whoStr == null then return false
	gone = state.departed
	who = self.findObj(whoStr)
	if who then
		if who isa Character then
			printWrap who.capName + " isn't going anywhere just now."
		else if ["path", "paths", "trail", "street", "road"].indexOf(whoStr) != null then
			self.leaveRoom
		else
			return false
		end if
		return true
	end if
	if gone == null or not gone.who.isCalled(whoStr) then return false
	if gone.from == self.location and state.turns - gone.turn <= 1 then
		for ex in self.location.contents
			if not (ex isa Exit) or ex.dest != gone.dest then continue
			ex.invoke
			return true
		end for
	end if
	printWrap "You've lost sight of " + gone.who.fullName + "."
	return true
end function

// Leave by the only obvious way out, or ask which way.
Player.leaveRoom = function
	if not self.canSee then
		printWrap "You can't see where you're going."
		return
	end if
	choices = []
	for ex in self.location.obviousExits
		if ex.dest != null then choices.push ex
	end for
	if choices.len == 1 then
		choices[0].invoke
	else if choices then
		printWrap "Which way?"
		self.location.listExits
	else
		printWrap "You don't see any way out."
	end if
end function

// "exit", "leave", "get out", "get off the bus", "leave the shop"; but
// "leave key" means drop it.  (Leaving by a named exit is the exit's job.)
Player.leaveCommand = function(cmd)
	if ["exit", "leave", "get out", "get off", "go out", "go outside", "leave here"].indexOf(cmd) != null then
		self.leaveRoom
		return true
	end if
	objStr = match(["get out of", "get off of", "get off", "go out of", "exit", "leave"], cmd)
	if objStr == null then return false
	obj = self.findObj(objStr, true)
	if obj and self.has(obj) and match("leave", cmd) != null then return self.drop(obj)
	names = plainWords(self.location.name).split + ["room", "place", "here", "area", "building", "shop", "store"]
	if names.indexOf(objStr.split[-1]) == null then return false
	self.leaveRoom
	return true
end function

// "shout X" is saying it, only louder.
Player.shoutCommand = function(cmd)
	verb = cmd.split[0]
	if shoutVerbs.indexOf(verb) == null then return false
	said = cmd[verb.len:].trim
	if not said then
		printWrap "You " + verb + ".  It doesn't help, but you feel a little better."
		return true
	end if
	for prep in ["at ", "to ", "for "]
		if said[:prep.len] != prep then continue
		who = self.findObj(plainWords(said[prep.len:]))
		if who isa Character then
			who.talk
			return true
		end if
	end for
	said = said.replace("""", "")
	if said[:4] == "for " then
		printWrap "You " + verb + " " + said + "."
	else
		printWrap "You " + verb + ", """ + said + """"
	end if
	self.converse said
	return true
end function

// Whether we can see.  A game overrides this for blindness (eyes
// covered, say); then look shows only blindMsg, and blindRefusal keeps
// us from looking at things or walking anywhere (but not from fleeing).
Player.canSee = function
	return true
end function
Player.blindMsg = "You can't see anything."

// What to say, instead of doing cmd, when we can't see (or null to let
// cmd go ahead).  It still takes a turn.
Player.blindRefusal = function(cmd)
	words = cmd.split
	if isExitsCommand(cmd) or ["look", "examine", "read", "search", "list",
	  "show", "check", "view"].indexOf(words[0]) != null then return self.blindMsg
	if cmd == "run away" then return null
	if directions.indexOf(words[0]) != null or ["go", "walk", "run", "head",
	  "enter", "exit", "leave"].indexOf(words[0]) != null then
		return "You can't see where you're going."
	end if
	return null
end function

// "flee": out a random obvious exit (one not locked), even blind.
// Whether the player may go through exit (a game overrides this: say
// why not, and return false).  The exit is open and leads somewhere.
Player.canPass = function(exit)
	return true
end function

// Text to print as the player goes through exit (or null): a game
// overrides this ("You lug the rock north.").
Player.travelMsg = function(exit)
	return null
end function

Player.flee = function
	choices = []
	for ex in self.location.obviousExits
		if ex.dest != null and not ex.locked then choices.push ex
	end for
	if not choices then
		printWrap "There's nowhere to flee to!"
		return
	end if
	ex = choices[floor(rnd * choices.len)]
	if not self.canSee then
		printWrap "You turn and flee blindly!"
	else if directions.indexOf(ex.name) != null then
		printWrap "You flee " + ex.name + "!"
	else
		printWrap "You flee through the " + ex.fullName + "!"
	end if
	ex.invoke
end function

// "tell X to Y" (an order: X.order(Y)), "tell X about Y" (as "ask X
// about Y"), "tell X Y" (an order, when X names someone).
Player.tell = function(rest)
	rest = rest.trim
	whoStr = rest
	order = null
	i = rest.indexOf(" to ")
	j = rest.indexOf(" about ")
	if j != null and (i == null or j < i) then
		self.ask rest
		return
	end if
	if i != null then
		whoStr = rest[:i]
		order = rest[i+4:].trim
	else
		// "tell hans wait": the longest start that names something
		words = rest.split
		for k in range(words.len - 1, 1, -1)
			if words.len < 2 then break
			if not self.findObj(words[:k].join) then continue
			whoStr = words[:k].join
			order = words[k:].join
			break
		end for
	end if
	if not whoStr then
		printWrap "Tell whom?"
		return
	end if
	who = self.findObj(whoStr)
	if not who then
		printWrap "You don't see any " + whoStr + " here."
		return
	end if
	if not (who isa Character) then
		printWrap "You get no answer from the " + who.name + "."
		return
	end if
	state.it = who.name
	if not order then
		printWrap "What do you want to tell " + who.fullName + "?"
		return
	end if
	who.order order
end function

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
				if item.salient and item != Player and not (item isa Exit) and not (item isa Character) and not item.fixed then result.push item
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

	if cmd == "score" then
		showScore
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
		self.converse said
		return true
	end if

	if self.shoutCommand(cmd) or self.showCommand(cmd) or self.followCommand(cmd) or self.tradeCommand(cmd) then return true
	if cmd == "yes" or cmd == "no" then
		printWrap "That was a rhetorical question."
		return true
	end if

	if cmd == "ask" or cmd.indexOf("ask ") == 0 then
		self.ask cmd[4:]
		return true
	end if

	if cmd == "flee" or cmd == "run away" or cmd.indexOf("flee ") == 0 then
		self.flee
		return true
	end if

	if cmd == "tell" or cmd.indexOf("tell ") == 0 then
		self.tell cmd[5:]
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
			if target isa Exit then
				targetName = "the " + targetName
			else if target.a != "" and not (target isa Character) then
				targetName = "the " + target.name
			end if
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

	if self.buyCommand(cmd) or self.sellCommand(cmd) then return true
	if self.wearCommand(cmd) then return true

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

	if pass == 2 and self.leaveCommand(cmd) then return true

	return super.handleCommand(cmd, pass)
end function

Player.get = function(obj)
	if obj.location == Player then
		printWrap "You're already holding the " + obj.name + "."
		return true
	end if
	if obj.location isa Character then
		obj.location.letGo obj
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
	if obj.worn then printWrap "(taking it off first)"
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

// Whether we hold obj (in hand, or in something in hand).
Player.has = function(obj)
	loc = obj.location
	return loc == self or (loc != null and loc.location == self)
end function

// Our money piles: in hand, or in something in hand.
Player.moneyPiles = function
	result = []
	for item in self.contents
		if item isa Money then result.push item
		for sub in item.contents
			if sub isa Money then result.push sub
		end for
	end for
	return result
end function

// How much money we're carrying.
Player.cash = function
	total = 0
	for pile in self.moneyPiles
		total += pile.count
	end for
	return total
end function

// Spend amount (assumed to be no more than our cash).
Player.pay = function(amount)
	for pile in self.moneyPiles
		if amount <= 0 then break
		take = amount
		if pile.count < take then take = pile.count
		pile.count -= take
		amount -= take
		if pile.count == 0 then pile.moveTo null
	end for
end function

// Get amount of money.
Player.receive = function(amount)
	if amount <= 0 then return
	m = new Money
	m.count = amount
	m.moveTo self
end function

// The Characters here.
Player.charactersHere = function
	result = []
	for item in self.location.contents
		if item isa Character then result.push item
	end for
	return result
end function

// "buy X" or "buy X from Y".  Return true if cmd is a buy command.
Player.buyCommand = function(cmd)
	verbs = ["buy", "purchase"]
	seller = null
	objStrs = matchPrep(verbs, "from", cmd)
	if objStrs then
		objStr = objStrs[0]
		seller = self.findObj(objStrs[1])
		if not seller then
			printWrap "You don't see any " + objStrs[1] + " here."
			return true
		end if
		if not (seller isa Character) then
			printWrap "You can't buy anything from " + seller.fullName + "."
			return true
		end if
	else
		objStr = match(verbs, cmd)
		if objStr == null then return false
	end if
	item = self.findObj(objStr, true)
	if item and self.has(item) then
		printWrap "You've already got that!"
		return true
	end if
	if item then state.it = objStr
	if seller == null then
		if item and item.location isa Character then
			seller = item.location
		else
			sellers = self.charactersHere
			if not sellers then
				printWrap "There's nobody here to buy it from."
				return true
			end if
			seller = sellers[0]
		end if
	end if
	if item == null or item.location != seller then
		seller.noStock objStr
	else
		seller.sell item
	end if
	return true
end function

// "sell X" or "sell X to Y".  Return true if cmd is a sell command.
Player.sellCommand = function(cmd)
	buyer = null
	objStrs = matchPrep("sell", "to", cmd)
	if objStrs then
		objStr = objStrs[0]
		buyer = self.findObj(objStrs[1])
		if not buyer then
			printWrap "You don't see any " + objStrs[1] + " here."
			return true
		end if
		if not (buyer isa Character) then
			printWrap "You can't sell anything to " + buyer.fullName + "."
			return true
		end if
	else
		objStr = match("sell", cmd)
		if objStr == null then return false
	end if
	item = self.findObj(objStr, true)
	if not item or not self.has(item) then
		printWrap "You don't have any " + objStr + "."
		return true
	end if
	state.it = objStr
	if item isa Money then
		printWrap "That's not quite how money works."
		return true
	end if
	if buyer == null then
		chars = self.charactersHere
		for c in chars
			if c.buys then
				buyer = c
				break
			end if
		end for
		if buyer == null and chars then buyer = chars[0]
		if buyer == null then
			printWrap "There's nobody here to sell it to."
			return true
		end if
	end if
	buyer.buy item
	return true
end function

// Handle "wear X", "put on X", "remove X", "take off X".  Return true
// if the command was one of those.
Player.wearCommand = function(cmd)
	objStr = match(["wear", "don", "put on"], cmd)
	if objStr then
		obj = self.findObj(objStr, true)
		if not obj then
			printWrap "You don't see any " + objStr + " here."
			return true
		end if
		state.it = obj.name
		if obj.worn then
			printWrap "You're already wearing that."
		else if not obj.wearable then
			printWrap "You can't wear that."
		else
			if obj.location != self then
				if obj.location isa Character then
					obj.location.letGo obj
					return true
				end if
				if not obj.canGet then return true
				obj.moveTo self
			end if
			obj.wear
		end if
		return true
	end if
	objStr = match(["remove", "doff", "take off"], cmd)
	if objStr then
		obj = self.findObj(objStr, true)
		if not obj or not obj.worn then
			printWrap "You're not wearing that."
		else
			state.it = obj.name
			obj.takeOff
		end if
		return true
	end if
	return false
end function

// "goals": what the player is trying to do.  Takes no time.  A game
// overrides this to say something useful.
Player.showGoals = function
	printWrap "That's for you to work out."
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
	print "   exits -- list the obvious exits"
	print "   score -- see how you're doing"
	print "   goals -- remind yourself what you're trying to do"
	print "   save, restore -- save the game, or go back to a save"
	print "      (save NAME and restore NAME keep several)"
	print "   restart -- start over from the beginning"
	print "   look widget (or x widget) -- examine an object called ""widget"""
	print "   talk to Bob, ask Bob about widget -- chat with people"
	print "   say ""hello"" -- say something to anyone listening"
	print "   ask Bob for widget, show widget to Bob, follow Bob"
	print "   tell Bob to wait (or Bob, wait) -- ask someone to do something"
	print "   get all, drop all -- take or drop everything you can"
	print "   flee -- run away (in no particular direction)"
	print "   again (or g) -- repeat your last command"
	print "   quit -- quit the game"
end function

//----------------------------------------------------------------------
// Command helper functions
//----------------------------------------------------------------------

look = function(verbose=false)
	room = Player.location
	if not Player.canSee then
		printWrap Player.blindMsg
		return
	end if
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

// Return "1 point" or "n points".
pointsPhrase = function(n)
	if n == 1 then return "1 point"
	return n + " points"
end function

awardPoints = function(points, forWhat)
	"Add points to the score, for forWhat (e.g. ""finding Nilrem""), " +
	"and tell the player."
	state.score += points
	state.lastAward = points
	state.lastAwardFor = forWhat
	state.lastAwardTurn = state.turns
	printWrap "[Your score just went up by " + pointsPhrase(points) + ".]"
end function

// Print the score, and the most recent award.
showScore = function
	s = "You have " + pointsPhrase(state.score)
	if state.maxScore != null then s += ", out of " + state.maxScore + " possible"
	s += "."
	if state.lastAward then
		s += "  Most recently, you got " + pointsPhrase(state.lastAward)
		if state.lastAwardFor then s += " for " + state.lastAwardFor
		s += "."
	end if
	printWrap s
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
// Death
//----------------------------------------------------------------------

die = function(msg)
	"Kill the player: print msg (if any) and end the turn.  The main " +
	"loop then offers to restore a saved game, restart, or quit."
	if msg then printWrap msg
	state.dead = true
end function

win = function
	"End the game happily (the caller has already said so, and shown " +
	"the score).  The main loop then asks what next, as for a death."
	state.won = true
	state.dead = true
end function

// After a death: show the banner and score.  Then (or after a win) ask
// what next.
afterDeath = function
	if not state.won then
		print
		for line in state.deathBanner
			print line
		end for
		print
		max = state.maxScore
		if max == null then max = "?"
		printWrap state.deathSummary.replace("{score}", str(state.score)).replace("{max}", str(max)).replace("{turns}", str(state.turns))
	end if
	while true
		print
		slot = latestSave
		if slot then
			printWrap "Would you like to RESTORE your last saved game, RESTART from the beginning, or QUIT?"
		else
			printWrap "Would you like to RESTART from the beginning, or QUIT?"
		end if
		line = input(state.prompt)
		if line == null then
			state.done = true
			return
		end if
		words = line.trim.lower.split
		if not words then continue
		w = words[0]
		if ["restore", "load", "r"].indexOf(w) != null then
			if not slot then
				printWrap "There's no saved game to restore."
			else if restoreGame(slot) then
				return
			end if
		else if ["restart", "start", "begin"].indexOf(w) != null then
			restartGame
			return
		else if ["quit", "q", "exit"].indexOf(w) != null then
			state.done = true
			return
		end if
	end while
end function

//----------------------------------------------------------------------
// Saving and restoring
//
// The game's state is everything reachable from the globals: every
// object, and the state map.  When the game starts (in run), we number
// every map we can reach, in a fixed order, and record what each one
// holds.  A saved game lists, by number, each map whose contents have
// changed since then, plus any maps made during play (such as a pile of
// coins split off from another).  Restoring puts every numbered map back
// as it was saved (or as it began, if it wasn't in the file), in place,
// so all references to it stay good.  Restarting is the same thing with
// nothing in the file.
//
// Functions are code, not state, so they're never saved; a map key that
// holds a function is left alone.  Neither are the keys in
// saveIgnoreKeys, which describe this run rather than the game (and
// the snapshot itself).
// Numbers keep about six significant digits.
//
// A save file only fits the game that wrote it: change the game, and old
// saves won't load (we check, and say so).
//----------------------------------------------------------------------

saveIgnoreKeys = {"__id":1, "commandCounts":1, "logPath":1, "saveDir":1, "lastSave":1,
  "fastMode":1, "snapshot":1}

snapshot = {}
snapshot.nodes = []     // the maps that existed at the start, by number
snapshot.initial = []   // what each held then, encoded
snapshot.signature = ""

setSaveDir = function(path)
	"Put saved games in the folder at path.  The TA_SAVEDIR environment " +
	"variable, if set, overrides it."
	state.saveDir = env.get("TA_SAVEDIR", path)
end function

// Escaping for strings, so they never contain the characters we use to
// separate things.  (% must come first in, and last out.)
saveEscapes = [["%", "%25"], [";", "%3B"], ["=", "%3D"], [",", "%2C"],
  ["[", "%5B"], ["]", "%5D"], [char(10), "%0A"], [char(13), "%0D"],
  [char(9), "%09"]]

saveEscape = function(s)
	for pair in saveEscapes
		if s.indexOf(pair[0]) != null then s = s.replace(pair[0], pair[1])
	end for
	return s
end function

saveUnescape = function(s)
	if s.indexOf("%") == null then return s
	for i in range(saveEscapes.len - 1)
		pair = saveEscapes[i]
		s = s.replace(pair[1], pair[0])
	end for
	return s
end function

// Return the number of map m within ctx (a map with nodes, the list of
// maps numbered so far), numbering it now if need be.  We remember a
// map's number in its __id; a copy of a map (self + {}) copies that too,
// so check that the number really leads back to this map.
saveIdOf = function(m, ctx)
	if m.hasIndex("__id") then
		id = m["__id"]
		if id isa number and id < ctx.nodes.len and refEquals(ctx.nodes[id], m) then return id
	end if
	id = ctx.nodes.len
	m["__id"] = id
	ctx.nodes.push m
	return id
end function

// Encode one value: ~ null, #number, $string, @map, [list,...], F function.
saveEncodeValue = function(v, ctx)
	if @v isa funcRef then return "F"
	if v == null then return "~"
	if v isa number then return "#" + str(v)
	if v isa string then return "$" + saveEscape(v)
	if v isa map then return "@" + saveIdOf(v, ctx)
	if v isa list then
		parts = []
		for item in v
			parts.push saveEncodeValue(@item, ctx)
		end for
		return "[" + parts.join(",") + "]"
	end if
	return "~"
end function

// Encode a map's contents (not functions, nor ignored keys): key=value;...
saveEncodeNode = function(m, ctx)
	parts = []
	for k in m.indexes
		if k isa string and saveIgnoreKeys.hasIndex(k) then continue
		v = @m[@k]
		if @v isa funcRef then continue
		parts.push saveEncodeValue(@k, ctx) + "=" + saveEncodeValue(@v, ctx)
	end for
	return parts.join(";")
end function

// Decode a value; nodes is the list of maps by number.
saveDecodeValue = function(s, nodes)
	if s == "~" or s == "F" or s == "" then return null
	c = s[0]
	if c == "#" then return val(s[1:])
	if c == "$" then return saveUnescape(s[1:])
	if c == "@" then return nodes[val(s[1:])]
	if c == "[" then
		inner = s[1:-1]
		result = []
		if inner == "" then return result
		if inner.indexOf("[") == null then
			for part in inner.split(",")
				result.push saveDecodeValue(part, nodes)
			end for
			return result
		end if
		// nested lists: split at the commas that aren't inside brackets
		depth = 0
		start = 0
		for i in range(0, inner.len - 1)
			ch = inner[i]
			if ch == "[" then
				depth += 1
			else if ch == "]" then
				depth -= 1
			else if ch == "," and depth == 0 then
				result.push saveDecodeValue(inner[start:i], nodes)
				start = i + 1
			end if
		end for
		result.push saveDecodeValue(inner[start:], nodes)
		return result
	end if
	return null
end function

// Make map m hold what enc (from saveEncodeNode) describes.
saveApplyNode = function(m, enc, nodes)
	keys = []
	vals = []
	if enc != "" then
		for entry in enc.split(";")
			eq = entry.indexOf("=")
			keys.push saveDecodeValue(entry[:eq], nodes)
			vals.push saveDecodeValue(entry[eq+1:], nodes)
		end for
	end if
	// remove keys that weren't there (leaving functions and ignored keys)
	for k in m.indexes
		if k isa string and saveIgnoreKeys.hasIndex(k) then continue
		if @m[@k] isa funcRef then continue
		found = false
		for k2 in keys
			if refEquals(@k, @k2) or (not (@k isa map) and @k == @k2) then
				found = true
				break
			end if
		end for
		if not found then m.remove @k
	end for
	for i in keys.indexes
		k = @keys[i]
		v = @vals[i]
		// refill a list in place, as something else may share it
		if v isa list and m.hasIndex(@k) and @m[@k] isa list then
			cur = m[@k]
			while cur.len > 0
				cur.pop
			end while
			for item in v
				cur.push @item
			end for
		else
			m[@k] = @v
		end if
	end for
end function

// Number every map reachable from the globals, in a fixed order, and
// record what each holds.  Called once, when the game starts.
takeSnapshot = function
	ctx = {"nodes":[]}
	stack = [globals]
	while stack
		m = stack.pop
		if m.hasIndex("__id") then
			id = m["__id"]
			if id isa number and id < ctx.nodes.len and refEquals(ctx.nodes[id], m) then continue
		end if
		saveIdOf m, ctx
		// find the maps it leads to (in its keys, values, and lists)
		keys = m.indexes
		strKeys = []
		otherKeys = []
		for k in keys
			if k isa string then strKeys.push k else otherKeys.push @k
		end for
		strKeys.sort
		found = []
		for k in strKeys + otherKeys
			if k isa string and saveIgnoreKeys.hasIndex(k) then continue
			v = @m[@k]
			if @v isa funcRef then continue
			saveFindMaps @k, found
			saveFindMaps @v, found
		end for
		// push in reverse, so we visit them in order
		if found then
			for i in range(found.len - 1, 0)
				stack.push found[i]
			end for
		end if
	end while
	snapshot.nodes = ctx.nodes
	snapshot.initial = []
	keyCount = 0
	for m in ctx.nodes
		snapshot.initial.push saveEncodeNode(m, ctx)
		keyCount += m.len
	end for
	snapshot.signature = ctx.nodes.len + "/" + keyCount
end function

saveFindMaps = function(v, found)
	if @v isa funcRef then return
	if v isa map then
		found.push v
	else if v isa list then
		for item in v
			saveFindMaps @item, found
		end for
	end if
end function

// Encode the game as it is now: the lines of a save file.
saveEncodeGame = function
	ctx = {"nodes": snapshot.nodes[:]}
	lines = ["SAVE 1 " + snapshot.signature]
	i = 0
	// (new maps get numbers as we go, so ctx.nodes may grow as we loop)
	while i < ctx.nodes.len
		enc = saveEncodeNode(ctx.nodes[i], ctx)
		if i >= snapshot.nodes.len then
			lines.push i + char(9) + enc
		else if enc != snapshot.initial[i] then
			lines.push i + char(9) + enc
		end if
		i += 1
	end while
	return lines
end function

// Put the game in the state the lines of a save file describe.  Return
// true on success, or false (after printing why) if it doesn't fit.
saveDecodeGame = function(lines)
	if not lines or lines[0] != "SAVE 1 " + snapshot.signature then
		printWrap "That saved game is from a different version of this game, so it can't be restored."
		return false
	end if
	encs = {}
	nodes = snapshot.nodes[:]
	for line in lines[1:]
		tab = line.indexOf(char(9))
		if tab == null then continue
		id = val(line[:tab])
		encs[id] = line[tab+1:]
		// a map made during play: make a fresh one to fill in
		while nodes.len <= id
			nodes.push {}
		end while
	end for
	for id in range(0, nodes.len - 1)
		if encs.hasIndex(id) then
			saveApplyNode nodes[id], encs[id], nodes
		else if id < snapshot.initial.len then
			saveApplyNode nodes[id], snapshot.initial[id], nodes
		end if
	end for
	return true
end function

savePath = function(slot)
	return file.child(state.saveDir, slot + ".sav")
end function

// Return a save name typed by the player, cleaned up, or null (after
// saying why) if it won't do.
saveSlotName = function(name)
	name = name.trim
	if name and name[0] == """" then name = name[1:]
	if name and name[-1] == """" then name = name[:-1]
	name = name.trim.lower
	if not name then return "game"
	for c in name
		if "abcdefghijklmnopqrstuvwxyz0123456789-_".indexOf(c) == null then
			printWrap "Please use only letters and numbers in the name of a saved game."
			return null
		end if
	end for
	return name
end function

// The save to go back to: the last one saved or restored in this
// session, or failing that, the newest in the save folder (or null).
latestSave = function
	if state.lastSave and file.exists(savePath(state.lastSave)) then return state.lastSave
	names = file.children(state.saveDir)
	if names == null then return null
	best = null
	bestDate = ""
	for name in names
		if name.len < 5 or name[-4:] != ".sav" then continue
		info = file.info(file.child(state.saveDir, name))
		if info and info.date > bestDate then
			best = name[:-4]
			bestDate = info.date
		end if
	end for
	return best
end function

saveGame = function(slot)
	if not file.exists(state.saveDir) then file.makedir state.saveDir
	f = file.open(savePath(slot), "w")
	if f == null then
		printWrap "Sorry, the game couldn't be saved."
		return
	end if
	for line in saveEncodeGame
		f.writeLine line
	end for
	f.close
	state.lastSave = slot
	printWrap "Game saved as """ + slot + """."
end function

restoreGame = function(slot)
	"Restore the saved game called slot.  Return true on success."
	path = savePath(slot)
	if not file.exists(path) then
		printWrap "There's no saved game called """ + slot + """."
		return false
	end if
	if not saveDecodeGame(file.readLines(path)) then return false
	state.lastSave = slot
	printWrap "Restored """ + slot + """."
	print
	look true
	return true
end function

restartGame = function
	saveDecodeGame ["SAVE 1 " + snapshot.signature]
	print
	if @introFunc != null then introFunc
	look
end function

introFunc = null

// Handle the commands that work outside the game: saving and such.
// Return null if cmd isn't one of them, else whether to go on with the
// rest of the line.
metaCommand = function(cmd)
	words = cmd.split
	verb = words[0]
	rest = words[1:].join
	// ("save a" names a game, but "save the game" doesn't)
	if words.len > 2 and articles.indexOf(words[1]) != null then rest = words[2:].join
	if verb == "save" then
		if not rest and state.lastSave then rest = state.lastSave
		slot = saveSlotName(rest)
		if slot then saveGame slot
		return true
	end if
	if verb == "restore" or verb == "load" then
		if rest then
			slot = saveSlotName(rest)
		else
			slot = latestSave
			if not slot then printWrap "There's no saved game to restore."
		end if
		if slot then restoreGame slot
		return false
	end if
	if cmd == "restart" then
		restartGame
		return false
	end if
	if cmd == "goals" or cmd == "goal" then
		Player.showGoals
		return true
	end if
	return null
end function

//----------------------------------------------------------------------
// Command dispatch
//----------------------------------------------------------------------

// Offer a (parsed) command to everything that might handle it.
// Return true if something did.
dispatch = function(cmd)
	room = Player.location
	if room.intercept(cmd) then return true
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
		if not Player.findObj(objs[0]) then
			lots = new Money
			lots.count = 1000000
			if vp[0] == "give" and lots.isCalled(objs[0]) then
				if Player.cash then return "You don't have that much."
				return "You haven't any money."
			end if
			return "I don't know what " + objs[0] + " you mean."
		end if
		return "I don't know what " + objs[1] + " you mean."
	end for
	if not isVerb(words[0]) and not isQuoted(words[0]) then
		return "I don't know the word """ + words[0] + """."
	end if
	// "put X on Y": if X is here, it's Y that's the trouble
	for prep in ["on", "onto", "against", "across", "over", "under", "behind"]
		objs = matchPrep("put", prep, cmd)
		if not objs then continue
		for objStr in objs
			if not Player.findObj(objStr) then return "You don't see any " + objStr + " here."
		end for
		target = Player.findObj(objs[1])
		if target isa Character then
			targetName = target.fullName
		else
			targetName = "the " + objs[1]
		end if
		return "You can't put anything " + prep + " " + targetName + "."
	end for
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

// "take both glasses", "take two glasses", when the glasses are a single
// thing with a plural name: drop the number.  ("both coins", of a
// countable thing, means "two coins".  "take both" is any such pair here.)
bothWords = function(words)
	if speechVerbs.indexOf(words[0]) != null or ["ask", "tell"].indexOf(words[0]) != null then return words
	idx = null
	for w in ["both", "two", "2"]
		if idx == null then idx = words.indexOf(w)
	end for
	if idx == null or idx == 0 then return words
	after = words[idx+1:]
	if after and after[0] == "of" then after = after[1:]
	if not after then
		if words[idx] != "both" then return words
		places = Player.location.contents + Player.contents
		if words[0] == "drop" then places = Player.contents
		for item in places
			if item isa Thing and item.plural and item.salient and not (item isa Character) then
				return words[:idx] + item.name.lower.split
			end if
		end for
		return words
	end if
	for i in range(after.len, 1)
		obj = Player.findObj(after[:i].join)
		if obj == null then continue
		if obj isa CountableThing then return words[:idx] + ["two"] + after
		if obj isa Thing and obj.plural then return words[:idx] + after
	end for
	return words
end function

// Reword a command that's only another way to say a common one, so that
// handlers needn't know them all:
//   "greet X" -> "talk to X"; "order X", "purchase X" -> "buy X" (but
//   "order X to Y" -> "tell X to Y"); "hand", "offer", "pay" and
//   "donate X to Y" -> "give X to Y"; "give X Y" (when X names a
//   character here) -> "give Y to X", and likewise "show X Y";
//   "lift X" -> "get X"; "jump southeast" -> "southeast"
reword = function(cmd)
	words = bothWords(cmd.split)
	cmd = words.join
	verb = words[0]
	rest = words[1:].join
	if verb == "greet" then
		if not rest then return "hello"
		return "talk to " + rest
	end if
	if verb == "lift" and rest then return "get " + rest
	if verb == "steal" and rest then return "get " + rest
	if cmd == "out" then return "exit"
	if verb == "crawl" and directions.indexOf(rest) != null then return rest
	// "jump southeast" is just going there (but "jump down" may be a real jump)
	if ["jump", "leap", "dive"].indexOf(verb) != null and rest != "up" and rest != "down" and
	  directions.indexOf(rest) != null then return rest
	if verb == "order" and matchPrep("order", "to", cmd) then return "tell " + rest
	if not rest then return cmd   // ("order" alone: "Order what?")
	if verb == "order" or verb == "purchase" then return "buy " + rest
	if ["give", "show", "hand", "offer", "pay", "donate"].indexOf(verb) == null then return cmd
	newVerb = "give"
	if verb == "show" then newVerb = "show"
	if words.indexOf("to") != null then
		if not matchPrep(verb, "to", cmd) then return cmd   // ("donate to X")
		return newVerb + " " + rest
	end if
	for i in range(words.len - 1, 1, -1)
		if words.len < 3 or i < 2 then break
		for c in Player.charactersHere
			if c.isCalled(words[1:i].join) then return newVerb + " " + words[i:].join + " to " + words[1:i].join
		end for
	end for
	if verb == "hand" or verb == "offer" then return (newVerb + " " + rest).trim
	return cmd
end function

// Whether the "it" at words[idx] stands for the last object mentioned:
// not in something you say ("say can you do it").
meansObject = function(words, idx)
	verb = words[0]
	if speechVerbs.indexOf(verb) != null then return false
	if verb == "ask" or verb == "tell" then
		if idx == 1 or words[idx-1] == "about" or words[idx-1] == "for" then return true
		return words[:idx].indexOf("to") != null   // an order
	end if
	return true
end function

// Count a command by its verb, as the player typed it (but "examine" for
// "x", and so on).  Commands that fail count too, but not unknown words.
// The counts are the player's, not the game's: RESTORE and RESTART don't
// change them (see saveIgnoreKeys).
countCommand = function(cmd)
	verb = cmd.split[0]
	if not isVerb(verb) then return
	if verb == "help" and cmd != verb then return   // ("help hans" doesn't list anything)
	state.commandCounts[verb] = timesUsed(verb) + 1
end function

// How many times the player has used this verb.
timesUsed = function(verb)
	return state.commandCounts.get(verb, 0)
end function

// Suggest HELP to a player who has never used it, and hasn't scored in
// more than helpTipTurns turns (nor had this tip in as long).
helpTipTurns = 30
helpTip = function
	if state.done or state.dead or timesUsed("help") then return
	since = state.lastAwardTurn
	if state.lastTipTurn > since then since = state.lastTipTurn
	if state.turns - since <= helpTipTurns then return
	state.lastTipTurn = state.turns
	print
	printWrap "[Tip: enter HELP to list some of the available commands.]"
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
	if idx != null and meansObject(words, idx) then
		if not state.it then
			printWrap "I don't know what you mean by ""it""."
			return false
		end if
		words[idx] = state.it
		cmd = words.join
	end if

	countCommand cmd
	cmd = reword(cmd)

	meta = metaCommand(cmd)
	if meta != null then return meta

	state.lastExit = null
	blindMsg = null
	if not Player.canSee then blindMsg = Player.blindRefusal(cmd)
	if blindMsg then
		printWrap blindMsg
	else if not dispatch(cmd) then
		reportFailure cmd
		Player.location.commandFailed cmd
		return false
	end if
	if state.dead then return false

	// end of turn
	Player.location.tidy
	state.turns += 1
	for d in daemons[:]
		d.tick
		if state.dead then return false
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
	state.dropRest = false
	cmds = parseInput(line)
	if not cmds then printWrap "I beg your pardon?"   // (takes no time)
	left = cmds.len
	for cmd in cmds
		left -= 1
		if not execute(cmd) then
			if left and ["restore", "load", "restart"].indexOf(cmd.split[0]) != null then
				printWrap "(The rest of that line is ignored.)"
			end if
			break
		end if
		if state.done or state.dropRest then break
	end for
	helpTip
end function

//----------------------------------------------------------------------
// Main loop
//----------------------------------------------------------------------

run = function(intro=null)
	"Play the game: call intro (if given; again on a restart), look " +
	"around, and take commands until the game is done."
	outer.introFunc = @intro
	takeSnapshot
	if @intro != null then intro
	look
	while not state.done
		if state.dead then
			afterDeath
			continue
		end if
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
