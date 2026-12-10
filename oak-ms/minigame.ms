// McSlop cooking mini-game.

import "chars"
import "mathUtil"
max = @mathUtil.max; min = @mathUtil.min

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
		text2.print label, ""
		return
	end if
	if hotKey then
		text2.color = color.white
		text2.print label[0], ""
		label = label[1:]
	end if
	text2.color = "#C8C8FFFF"
	text2.print label, ""
end function


Item = {}
Item.name = "Item"
Item.x = 60
Item.y = 25
Item.targetX = 0
Item.targetY = 0
Item.drawFunc = null
Item.speed = 0
Item.Make = function(name, drawFunc, x, y, targetX, targetY)
	item = new self
	item.name = name
	item.drawFunc = @drawFunc
	item.x = x
	item.y = y
	if targetX == null then item.targetX = x else item.targetX = targetX
	if targetY == null then item.targetY = y else item.targetY = targetY
	return item
end function
Item.update = function
	if self.targetX == self.x and self.targetY == self.y then return
	dist = mathUtil.distance([self.x,self.y], [self.targetX,self.targetY])
	if dist < 10 then
		self.speed = max(1, self.speed - 0.25)
	else
		self.speed = min(4, self.speed + 0.25)
	end if
	self.x = mathUtil.moveTowards(self.x, self.targetX, self.speed)
	self.y = mathUtil.moveTowards(self.y, self.targetY, self.speed)
end function
Item.draw = function
	self.drawFunc self.x, self.y
end function

Station = {}
selectedStation = null
Station.isSelected = function
	return refEquals(selectedStation, self)
end function
Station.select = function; outer.selectedStation = self; end function
Station.handleKey = function(k); end function
Station.draw = function(x,y); end function
Station.update = function; end function

grill = new Station
grill.items = [null]*4
grill.burnerPos = [[0,0]] * 4
grill.draw = function(x,y)
	drawLabel "grill", x-2, y, assembly.isSelected, self.isSelected	
	for i in self.items.indexes
		bx = x - 7 + 9 * (i%2)
		by = y - 3 - 3 * floor(i/2)
		self.burnerPos[i] = [bx, by]
		text2.color = color.gray
		text2.column = bx; text2.row = by
		text2.print "'""'""'"""
		if not self.items[i] then continue
		self.items[i].update
		self.items[i].draw
	end for
end function

grill.update = function
	for item in self.items
		if item then item.update
	end for
end function

grill.handleKey = function(k)
	newItem = null
	if k == "b" then newItem = Item.Make("burger", @drawBurger, 60, 23)
	if k == "c" then newItem = Item.Make("chicken", @drawChicken, 60, 19)
	if newItem then
		for i in self.items.indexes
			if self.items[i] then continue
			newItem.targetX = self.burnerPos[i][0]
			newItem.targetY = self.burnerPos[i][1]+1
			self.items[i] = newItem
			break
		end for
	end if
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
	drawNuggets x+1, y+1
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
	grill.draw x, y
	
	// fryer
	x = 45; y = 21
	drawLabel "fryer", x-2, y, assembly.isSelected, fryer.isSelected
	
	// assembly  station
	x = 34; y = 9
	drawLabel "assembly", x-4, y, false, assembly.isSelected
	
end function

clear
textDisplays = [text, TextDisplay.Make]
text2 = textDisplays[1]
text2.clear

swapAndDraw = function
	drawAll
	textDisplays.push textDisplays.pull
	globals.text = textDisplays[0]
	globals.text2 = textDisplays[1]
	text.install 3
	text2.clear
end function

swapAndDraw
while true
	wait 0.1
	swapAndDraw
	if key.available then
		k = key.get
		if k == char(27) then break
		selectedStation.handleKey k
	end if
	grill.update
end while

text.color = color.orange
text.row = 26; print

