// McSlop cooking mini-game.

import "chars"

// Drawing functions: all draw to the offscreen text display, text2,
// and leave it with arbitrary color and cursor position.
drawBun = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#E5C100FF"
	text2.print chars.inverseOn + chars.buttonCapLeft + "    " + 
	  chars.buttonCapRight + chars.inverseOff
end function

drawSauce = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FFFFCC"
	text2.print " ~~~~ "
end function

drawTomato = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FF0000"
	text2.print "====="
end function

drawLettuce = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#88FF88"
	text2.print " wwwww"
end function

drawCheese = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FFDF00FF"
	text2.print "------"
end function

drawBurger = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#A36100FF"
	text2.print "######"
end function

drawChicken = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#E7D8B2FF"
	text2.print "******"
end function

drawNuggets = function(x,y)
	text2.row = y + 2
	text2.color = "#AB7B35FF"
	text2.column = x; text2.print "  *  "
	text2.column = x; text2.print " * * "
	text2.column = x; text2.print "* * *"
end function

drawFries = function(x,y)
	text2.row = y + 2
	text2.color = "#EACA00FF"
	text2.column = x; text2.print "|||||"
	text2.column = x; text2.print "|||||"
	text2.column = x; text2.print "|||||"
end function

drawLabel = function(label, x, y, hotKey=false, selected=false)
	text2.column = x; text2.row = y
	if selected then
		text2.color = "#FFFF00"
		print label, ""
		return
	end if
	if hotKey then
		text2.color = color.white
		print label[0], ""
		label = label[1:]
	end if
	text2.color = "#C8C8FFFF"
	print label, ""
end function


Station = {}
selectedStation = null
Station.isSelected = function
	return refEquals(selectedStation, self)
end function
Station.select = function; outer.selectedStation = self; end function
Station.handleKey = function(k); end function

grill = new Station
grill.handleKey = function(k)
	assembly.select
end function

fryer = new Station
fryer.handleKey = function(k)
	assembly.select
end function

assembly = new Station
assembly.handleKey = function(k)
	if k == "g" then
		grill.select
	else if k == "f" then
		fryer.select
	end if
end function
assembly.select

drawAll = function
	// grill ingredients
	x = 60; y = 22
	drawLabel "burger", x, y, grill.isSelected
	drawBurger x, y+1
	y -= 3
	drawLabel "chicken", x, y, grill.isSelected
	drawChicken x, y+1
	y -= 3
	
	// freezer ingredients
	y = 14
	drawLabel "nuggets", x, y, fryer.isSelected
	drawNuggets x, y+1
	y -= 5
	drawLabel "fries", x, y, fryer.isSelected
	drawFries x, y+1
	
	// assembly ingredients
	y = 6
	drawLabel "lettuce", x, y, assembly.isSelected
	drawLettuce x, y+1
	y -= 3
	drawLabel "tomato", x, y, assembly.isSelected
	drawTomato x, y+1
	y = 0
	drawLabel "sauce", x, y, assembly.isSelected
	drawSauce x, y+1
	
	// grill
	x = 20; y = 21
	drawLabel "grill", x-2, y, assembly.isSelected, grill.isSelected
	
	// fryer
	x = 45; y = 21
	drawLabel "fryer", x-2, y, assembly.isSelected, fryer.isSelected
	
	// assembly  station
	x = 34; y = 9
	drawLabel "assembly", x-4, y, false, assembly.isSelected
	
end function

clear
text2 = text
while true
	drawAll
	k = key.get
	if k == char(27) then break
	selectedStation.handleKey k
end while

text.color = color.orange
text.row = 26; print

