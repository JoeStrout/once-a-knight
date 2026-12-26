// saveLoad.ms
//
// Saves and restores a whole game: every map reachable from the globals the
// game has made (not those that were there before it, like Mini Micro's).
// Saved games go in a folder on disk or, where we can't write to one (as
// in Mini Micro on the web), in memory, where they last until the program
// ends.
//
// This module prints nothing, and knows nothing about text adventures;
// textAdventure.ms has the SAVE, RESTORE and RESTART commands that use it.
//
// Usage: ensureImport "saveLoad" (see importUtil) before making any globals,
// set the folder with setDir (or leave it null to save only in memory),
// and call takeSnapshot once the game is set up.  Then use save, load,
// revert (start over), exists, and latest.
//
// How it works: takeSnapshot numbers every map we can reach, in a fixed
// order, and records what each one holds.  A saved game lists, by number,
// each map whose contents have changed since then, plus any maps made
// during play (such as a pile of coins split off from another).  Loading
// puts every numbered map back as it was saved (or as it began, if it
// wasn't in the file), in place, so all references to it stay good.
// Reverting is the same thing with nothing in the file.
//
// Functions are code, not state, so they're never saved; a map key that
// holds a function is left alone.  Neither are the keys in ignoreKeys,
// which describe this run rather than the game.
// A map that's frozen when the game starts (Mini Micro has some) can't
// change, and everything in it is frozen too, so it just gets a number.
// Numbers keep about six significant digits.
//
// A saved game only fits the game that wrote it: change the game, and old
// saves won't load (load returns false).

//----------------------------------------------------------------------
// Settings and state
//----------------------------------------------------------------------

// Map keys never saved, nor changed by loading.  A program can add more.
// (This module is one, so that saved games in memory survive a load.)
ignoreKeys = {"__id":1, "saveLoad":1}

dir = null          // folder for saved games; null to use only memory
lastSlot = null     // name of the game last saved or loaded in this run
memorySaves = {}    // games saved in memory: name -> list of lines

// The globals that were here before the game (in Mini Micro, the ones that
// /sys/startup.ms makes) are none of our business.  Note them now, as we're
// imported; takeSnapshot puts in foreignGlobals the names of the ones the
// game hasn't since replaced with something of its own.
globalsAtImport = {}
for k in globals.indexes
	globalsAtImport[@k] = @globals[@k]
end for
foreignGlobals = {}

snapshot = {}
snapshot.nodes = []     // the maps that existed at the start, by number
snapshot.initial = []   // what each held then, encoded
snapshot.frozen = []    // the numbers of the ones that were frozen
snapshot.signature = ""

setDir = function(path)
	"Put saved games in the folder at path, or null to keep them in memory."
	outer.dir = path
end function

//----------------------------------------------------------------------
// Turning the game into text, and back
//----------------------------------------------------------------------

// Escaping for strings, so they never contain the characters we use to
// separate things.  (% must come first in, and last out.)
escapes = [["%", "%25"], [";", "%3B"], ["=", "%3D"], [",", "%2C"],
  ["[", "%5B"], ["]", "%5D"], [char(10), "%0A"], [char(13), "%0D"],
  [char(9), "%09"]]

escapeStr = function(s)
	for pair in escapes
		if s.indexOf(pair[0]) != null then s = s.replace(pair[0], pair[1])
	end for
	return s
end function

unescapeStr = function(s)
	if s.indexOf("%") == null then return s
	for i in range(escapes.len - 1)
		pair = escapes[i]
		s = s.replace(pair[1], pair[0])
	end for
	return s
end function

// Return the number map m already has within ctx, or null.  (ctx is a map
// with nodes, the list of maps numbered so far, and frozen, the numbers of
// the frozen ones.)  We remember a map's number in its __id; a copy of a
// map (self + {}) copies that too, so check that the number really leads
// back to this map.  A frozen map can't be given an __id, so look for it.
findId = function(m, ctx)
	if m.hasIndex("__id") then
		id = m["__id"]
		if id isa number and id < ctx.nodes.len and refEquals(ctx.nodes[id], m) then return id
	end if
	if isFrozen(m) then
		for id in ctx.frozen
			if refEquals(ctx.nodes[id], m) then return id
		end for
	end if
	return null
end function

// Return the number of map m within ctx, numbering it now if need be.
idOf = function(m, ctx)
	id = findId(m, ctx)
	if id != null then return id
	id = ctx.nodes.len
	if isFrozen(m) then ctx.frozen.push id else m["__id"] = id
	ctx.nodes.push m
	return id
end function

// Whether to leave key k of map m alone.  That includes any global whose
// name starts with an underscore (such as Mini Micro's _savedGlobals).
ignored = function(k, m)
	if not @k isa string then return false
	if ignoreKeys.hasIndex(k) then return true
	if not refEquals(m, globals) then return false
	return foreignGlobals.hasIndex(k) or (k and k[0] == "_")
end function

// Encode one value: ~ null, #number, $string, @map, [list,...], F function.
encodeValue = function(v, ctx)
	if @v isa funcRef then return "F"
	if v == null then return "~"
	if v isa number then return "#" + str(v)
	if v isa string then return "$" + escapeStr(v)
	if v isa map then return "@" + idOf(v, ctx)
	if v isa list then
		parts = []
		for item in v
			parts.push encodeValue(@item, ctx)
		end for
		return "[" + parts.join(",") + "]"
	end if
	return "~"
end function

// Whether v is something we can't save: a function, or a handle to
// something outside the game (an open file, or one of Mini Micro's
// displays).  A map key that holds one is left alone.
unsavable = function(v)
	if @v isa funcRef then return true
	if v == null then return false
	return not (v isa number or v isa string or v isa map or v isa list)
end function

// Encode a map's contents (not unsavable things, nor ignored keys):
// key=value;...
encodeNode = function(m, ctx)
	parts = []
	for k in m.indexes
		if ignored(@k, m) then continue
		v = @m[@k]
		if unsavable(@v) then continue
		parts.push encodeValue(@k, ctx) + "=" + encodeValue(@v, ctx)
	end for
	return parts.join(";")
end function

// Decode a value; nodes is the list of maps by number.
decodeValue = function(s, nodes)
	if s == "~" or s == "F" or s == "" then return null
	c = s[0]
	if c == "#" then return val(s[1:])
	if c == "$" then return unescapeStr(s[1:])
	if c == "@" then return nodes[val(s[1:])]
	if c == "[" then
		inner = s[1:-1]
		result = []
		if inner == "" then return result
		if inner.indexOf("[") == null then
			for part in inner.split(",")
				result.push decodeValue(part, nodes)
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
				result.push decodeValue(inner[start:i], nodes)
				start = i + 1
			end if
		end for
		result.push decodeValue(inner[start:], nodes)
		return result
	end if
	return null
end function

// Make map m hold what enc (from encodeNode) describes.
applyNode = function(m, enc, nodes)
	if isFrozen(m) then return
	keys = []
	vals = []
	if enc != "" then
		for entry in enc.split(";")
			eq = entry.indexOf("=")
			keys.push decodeValue(entry[:eq], nodes)
			vals.push decodeValue(entry[eq+1:], nodes)
		end for
	end if
	// remove keys that weren't there (leaving unsavable things and ignored keys)
	for k in m.indexes
		if ignored(@k, m) then continue
		if unsavable(@m[@k]) then continue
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
		if v isa list and m.hasIndex(@k) and @m[@k] isa list and not isFrozen(@m[@k]) then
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

// Whether a and b are the very same thing (or equal numbers or strings).
sameValue = function(a, b)
	if refEquals(@a, @b) then return true
	if @a isa number and @b isa number then return a == b
	if @a isa string and @b isa string then return a == b
	return false
end function

replacedGlobals = function
	"Return the names of globals that were here before the game, but which " +
	"it has replaced.  In Mini Micro these should be avoided, as they break " +
	"the shell: a global called display, for example, breaks clear."
	result = []
	for k in globalsAtImport.indexes
		// (every import of importUtil replaces these, with the same thing)
		if k == "importUtil" or k == "ensureImport" then continue
		old = @globalsAtImport[@k]
		if @old isa string and old == "PENDING" then continue   // (see importUtil)
		if not globals.hasIndex(@k) or not sameValue(@globals[@k], @old) then result.push @k
	end for
	return result
end function

// Number every map reachable from the game's globals, in a fixed order, and
// record what each holds.  Called once, when the game starts.
takeSnapshot = function
	outer.foreignGlobals = {}
	for k in globalsAtImport.indexes
		if not globals.hasIndex(@k) then continue
		if sameValue(@globals[@k], @globalsAtImport[@k]) then foreignGlobals[@k] = 1
	end for
	ctx = {"nodes":[], "frozen":[]}
	stack = [globals]
	while stack
		m = stack.pop
		if findId(m, ctx) != null then continue
		idOf m, ctx
		if isFrozen(m) then continue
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
			if ignored(@k, m) then continue
			v = @m[@k]
			if @v isa funcRef then continue
			findMaps @k, found
			findMaps @v, found
		end for
		// push in reverse, so we visit them in order
		if found then
			for i in range(found.len - 1, 0)
				stack.push found[i]
			end for
		end if
	end while
	snapshot.nodes = ctx.nodes
	snapshot.frozen = ctx.frozen
	snapshot.initial = []
	keyCount = 0
	for m in ctx.nodes
		if isFrozen(m) then enc = "" else enc = encodeNode(m, ctx)
		snapshot.initial.push enc
		keyCount += m.len
	end for
	snapshot.signature = ctx.nodes.len + "/" + keyCount
end function

findMaps = function(v, found)
	if @v isa funcRef then return
	if v isa map then
		found.push v
	else if v isa list then
		for item in v
			findMaps @item, found
		end for
	end if
end function

// Encode the game as it is now: the lines of a save file.
encodeGame = function
	ctx = {"nodes": snapshot.nodes[:], "frozen": snapshot.frozen[:]}
	lines = ["SAVE 1 " + snapshot.signature]
	i = 0
	// (new maps get numbers as we go, so ctx.nodes may grow as we loop)
	while i < ctx.nodes.len
		if snapshot.frozen.indexOf(i) != null then
			i += 1
			continue
		end if
		enc = encodeNode(ctx.nodes[i], ctx)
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
// true on success, or false (changing nothing) if it doesn't fit.
decodeGame = function(lines)
	if not lines or lines[0] != "SAVE 1 " + snapshot.signature then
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
			applyNode nodes[id], encs[id], nodes
		else if id < snapshot.initial.len then
			applyNode nodes[id], snapshot.initial[id], nodes
		end if
	end for
	return true
end function

//----------------------------------------------------------------------
// Saved games, on disk or in memory
//----------------------------------------------------------------------

pathOf = function(slot)
	return file.child(dir, slot + ".sav")
end function

// Write lines to the file for slot.  Return whether that worked.  (We read
// the file back to be sure: what a failed write returns, if anything,
// depends on where we're running.  Keep that in result, unused: an error
// value that nobody keeps stops the program.)
writeToDisk = function(slot, lines)
	if dir == null then return false
	if not file.exists(dir) then result = file.makedir(dir)
	if not file.exists(dir) then return false
	result = file.writeLines(pathOf(slot), lines)
	check = readFromDisk(slot)
	if check == null or check.len < lines.len then return false
	return check[0] == lines[0] and check[lines.len - 1] == lines[-1]
end function

// Return the lines of the file for slot, or null if there isn't one.
readFromDisk = function(slot)
	if dir == null or not file.exists(pathOf(slot)) then return null
	lines = file.readLines(pathOf(slot))
	if lines isa list then return lines
	return null
end function

save = function(slot)
	"Save the game under the name slot.  Return ""disk"" or ""memory"", " +
	"for where it went: memory if it couldn't be written to disk."
	lines = encodeGame
	outer.lastSlot = slot
	if writeToDisk(slot, lines) then
		if memorySaves.hasIndex(slot) then memorySaves.remove slot
		return "disk"
	end if
	memorySaves[slot] = lines
	return "memory"
end function

exists = function(slot)
	"Return whether there is a saved game called slot."
	if memorySaves.hasIndex(slot) then return true
	return dir != null and file.exists(pathOf(slot))
end function

load = function(slot)
	"Go back to the saved game called slot.  Return true on success, or " +
	"false (changing nothing) if it's missing or doesn't fit this game."
	// (one in memory is newer than any on disk; see save)
	if memorySaves.hasIndex(slot) then
		lines = memorySaves[slot]
	else
		lines = readFromDisk(slot)
	end if
	if not decodeGame(lines) then return false
	outer.lastSlot = slot
	return true
end function

revert = function
	"Put the game back as it was when takeSnapshot was called."
	decodeGame ["SAVE 1 " + snapshot.signature]
end function

latest = function
	"Return the name of the save to go back to: the last one saved or " +
	"loaded in this run or, failing that, the newest on disk (or null)."
	if lastSlot and exists(lastSlot) then return lastSlot
	if dir == null or not file.exists(dir) then return null
	names = file.children(dir)
	if not names isa list then return null
	best = null
	bestDate = ""
	for name in names
		if name.len < 5 or name[-4:] != ".sav" then continue
		info = file.info(file.child(dir, name))
		if info and info.date > bestDate then
			best = name[:-4]
			bestDate = info.date
		end if
	end for
	return best
end function

if locals == globals then
	print "saveLoad.ms is a library.  Run game.ms or gargoyle.ms instead."
end if
