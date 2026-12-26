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
// The mock does nothing, unless the environment variable TA_UI is set (and
// not "0"): then it prints, in square brackets, what it was asked to do.
//
// Run this file by itself to see a sample status bar.

import "importUtil"
ensureImport "mapUtil"

inMiniMicro = version.hostName == "Mini Micro"

columns = 68        // width of the Mini Micro screen, in characters
topRow = 25         // the top row of the screen (0 is the bottom)
exitsColumn = 25    // where the exits usually start in the status bar

//----------------------------------------------------------------------
// The device for Mini Micro
//----------------------------------------------------------------------

miniMicro = {}
miniMicro.bar = null        // the status bar: a text display in front of the usual one
miniMicro.barLayer = 2      // (the usual one is in layer 3)
miniMicro.barColor = "#FFFFCCFF"
miniMicro.barBackColor = "#334488FF"
miniMicro.clearColor = "#00000000"
miniMicro.soundDir = null
miniMicro.sounds = {}       // file name -> Sound, once loaded
miniMicro.playing = null    // the Sound now playing, if any
miniMicro.volume = 0.5

miniMicro.setUp = function(gameDir)
	self.soundDir = file.child(gameDir, "sounds")
	clear
	outer.text = display(3)
	display(self.barLayer).mode = displayMode.text
	self.bar = display(self.barLayer)
	self.hideStatus
end function

miniMicro.clearScreen = function
	text.clear
	text.row = topRow - 1   // (the status bar covers the top row)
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

//----------------------------------------------------------------------
// The mock device, for command-line MiniScript
//----------------------------------------------------------------------

mock = {}
mock.verbose = ["", "0"].indexOf(env.get("TA_UI", "0")) == null
mock.report = function(s)
	if self.verbose then print "[" + s + "]"
end function

mock.setUp = function(gameDir)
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

if inMiniMicro then device = miniMicro else device = mock

//----------------------------------------------------------------------
// What the game calls
//----------------------------------------------------------------------

soundName = null    // file name of the background sound now playing, or null

setUp = function(gameDir)
	"Get ready to play.  Sounds are in the sounds folder within gameDir."
	device.setUp gameDir
end function

tearDown = function
	"Clean up when the game is over."
	setSound null
	device.hideStatus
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

// Lay out the status bar: a string exactly as wide as the screen.
statusLine = function(place, exits, score)
	left = " " + place
	middle = ""
	if exits != null then
		if exits then middle = "Exits: " + exits.join(" ") else middle = "Exits: none"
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
	print "This is a test of ui.ms.  To play the game, run game.ms."
end if
