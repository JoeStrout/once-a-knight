// ui.ms
//
// The parts of Once a Knight's user interface that only Mini Micro can
// show: a status bar across the top of the screen, and background sounds.
//
// Everything that really touches the screen or the speaker is a method of
// a "device", of which there are two: miniMicro, and mock, which stands in
// for it in command-line MiniScript.  Anything that can be decided without
// Mini Micro (what the status bar says, when to change the sound) belongs
// outside the devices, so that our tests cover it.
//
// The mock does nothing, unless the environment variable TA_UI is set.  If
// that's 1, it prints, in square brackets, what it was asked to do with the
// status bar and sounds; if it's "styles", it marks each change of text
// style, like <room>.
//
// Run this file by itself to see a sample status bar.

import "importUtil"
ensureImport ["mapUtil", "stringUtil"]

inMiniMicro = version.hostName == "Mini Micro"
if inMiniMicro then ensureImport "minigame"

columns = 68        // width of the Mini Micro screen, in characters
topRow = 25         // the top row of the screen (0 is the bottom)
exitsColumn = 25    // where the exits usually start in the status bar

// Colors for each style of text in the main display (see setStyle in
// textAdventure.ms).
textColors = {}
textColors.main = "#C0C0C0FF"     // silver
textColors.room = "#6699FFFF"     // bright blue
textColors.aside = "#808080FF"    // gray
textColors.input = "#FFFF00FF"    // yellow

//----------------------------------------------------------------------
// The device for Mini Micro
//----------------------------------------------------------------------

miniMicro = {}
miniMicro.bar = null        // the status bar: a text display in front of the usual one
miniMicro.barLayer = 2      // (the usual one is in layer 3)
miniMicro.barColor = "#FFFFCCFF"
miniMicro.barBackColor = "#334488FF"
miniMicro.clearColor = "#00000000"
miniMicro.oldTextColor = null   // text color to go back to when we're done
miniMicro.soundDir = null
miniMicro.sounds = {}       // file name -> Sound, once loaded
miniMicro.playing = null    // the Sound now playing, if any
miniMicro.volume = 0.5

miniMicro.setUp = function(gameDir)
	self.soundDir = file.child(gameDir, "sounds")
	clear
	outer.text = display(3)
	self.oldTextColor = text.color
	display(self.barLayer).mode = displayMode.text
	self.bar = display(self.barLayer)
	self.hideStatus
end function

miniMicro.clearScreen = function
	text.clear
	text.row = topRow - 1   // (the status bar covers the top row)
end function

miniMicro.tearDown = function
	self.hideStatus
	text.color = self.oldTextColor
end function

miniMicro.setStyle = function(style)
	text.color = textColors[style]
end function

miniMicro.showStatus = function(line)
	self.bar.color = self.barColor
	self.bar.backColor = self.barBackColor
	self.bar.row = topRow
	self.bar.column = 0
	self.bar.print line, ""
end function

miniMicro.hideStatus = function
	self.bar.backColor = self.clearColor
	self.bar.clear
end function

// Play the named file (in the sounds folder) over and over.  If we haven't
// got it, or can't load it, that just means silence.
miniMicro.startSound = function(name)
	if not self.sounds.hasIndex(name) then
		path = file.child(self.soundDir, name)
		if not file.exists(path) then return
		snd = file.loadSound(path)
		if not snd isa map then return
		snd.loop = true
		self.sounds[name] = snd
	end if
	self.playing = self.sounds[name]
	self.playing.play self.volume
end function

miniMicro.stopSound = function
	if self.playing then self.playing.stop
	self.playing = null
end function

// Ask a yes-or-no question, and wait for the Y or N key.
miniMicro.askYesNo = function(prompt)
	print prompt + " ", ""
	key.clear
	while true
		k = str(key.get).lower
		if k == "y" or k == "n" then break
	end while
	print k.upper
	return k == "y"
end function

// Play the cooking mini-game, and return the pay.  (The game puts the
// status bar back before the next prompt.)
miniMicro.playCooking = function
	self.hideStatus
	return minigame.play
end function

//----------------------------------------------------------------------
// The mock device, for command-line MiniScript
//----------------------------------------------------------------------

mock = {}
mock.verbose = env.get("TA_UI", "0") == "1"
mock.showStyles = env.get("TA_UI", "0") == "styles"
mock.report = function(s)
	if self.verbose then print "[" + s + "]"
end function

mock.setUp = function(gameDir)
end function
mock.tearDown = function
	self.hideStatus
end function
mock.setStyle = function(style)
	if self.showStyles then print "<" + style + ">", ""
end function
mock.clearScreen = function
	self.report "clear screen"
end function
mock.showStatus = function(line)
	self.report line
end function
mock.hideStatus = function
	self.report "hide status bar"
end function
mock.startSound = function(name)
	self.report "start sound: " + name
end function
mock.stopSound = function
	self.report "stop sound"
end function

mock.askYesNo = function(prompt)
	while true
		line = input(prompt + " ")
		if line == null then return null   // (end of input)
		k = line.trim.lower[:1]
		if k == "y" or k == "n" then return k == "y"
	end while
end function
// The mini-game can't run here.  For testing, TA_COOKING_PAY says what
// to pretend it paid.
mock.playCooking = function
	self.report "cooking mini-game"
	pay = env.get("TA_COOKING_PAY", "")
	if pay == "" then return null
	return val(pay)
end function

if inMiniMicro then device = miniMicro else device = mock

//----------------------------------------------------------------------
// What the game calls
//----------------------------------------------------------------------

currentStyle = null // style of the text now being printed (see textColors)
soundName = null    // file name of the background sound now playing, or null

setUp = function(gameDir)
	"Get ready to play.  Sounds are in the sounds folder within gameDir."
	device.setUp gameDir
	outer.currentStyle = null
	setStyle "main"
end function

tearDown = function
	"Clean up when the game is over."
	setSound null
	device.tearDown
end function

setStyle = function(style)
	"Print what follows in the given style: a key of textColors."
	if style == currentStyle then return
	outer.currentStyle = style
	device.setStyle style
end function

startScreen = function
	"Clear the screen, status bar and all, for the game's introduction."
	setSound null
	device.hideStatus
	device.clearScreen
end function

setStatus = function(place, exits, score)
	"Update the status bar.  Exits is a list of short names, like ""NE""; " +
	"if it's null, the bar doesn't mention exits."
	device.showStatus statusLine(place, exits, score)
end function

setSound = function(name)
	"Play the sound file called name in the background, or null for " +
	"silence.  If it's already playing, let it carry on."
	if name == soundName then return
	if soundName != null then device.stopSound
	outer.soundName = name
	if name != null then device.startSound name
end function

askYesNo = function(prompt)
	"Ask a question to be answered with Y or N.  Return whether it was Y " +
	"(or null at the end of input: only in the CLI)."
	setStyle "input"
	result = device.askYesNo(prompt)
	setStyle "main"
	return result
end function

playCooking = function
	"Play the cooking mini-game.  Return how many coins the player earned, " +
	"or null if it can't be played here."
	return device.playCooking
end function

// Lay out the status bar: a string exactly as wide as the screen.
statusLine = function(place, exits, score)
	left = " " + place
	middle = ""
	if exits != null then
		if exits then middle = "(" + exits.join(" ") + ")" else middle = ""
	end if
	right = "Score: " + score + " "
	// the exits go in the same place every time, unless there are so many
	// that they'd run into the score
	start = exitsColumn
	room = columns - right.len - 2 - middle.len
	if start > room then start = room
	if left.len > start - 2 then
		if middle then left = left[:start - 2] else left = left[:columns - right.len - 2]
	end if
	line = left
	if middle then line += " " * (start - line.len) + middle
	return line + " " * (columns - right.len - line.len) + right
end function

if locals == globals then
	mock.verbose = true
	setUp file.curdir
	startScreen
	setStatus "Test Chamber", ["N", "SE", "UP"], 42
	for style in ["room", "main", "aside", "input", "main"]
		setStyle style
		print "This is the """ + style + """ style."
	end for
	print "This is a test of ui.ms.  To play the game, run game.ms."
end if
