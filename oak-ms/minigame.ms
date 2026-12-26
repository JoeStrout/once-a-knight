// McSlop cooking mini-game, for Mini Micro only.
//
// Import this and call minigame.play, which returns the pay in coins; or run
// this file by itself to try it.

import "importUtil"
ensureImport ["chars", "mathUtil", "textUtil"]
max = @mathUtil.max; min = @mathUtil.min

// Doneness of food:
RAW = 0
COOKED = 1
BURNT = 2

shiftLength = 180     // seconds the game lasts
timeLeft = shiftLength
score = 0             // total points earned
textDisplays = null   // the two displays we draw on in turn (see play)
text2 = null          // the one of those that's now offscreen
pointsPerCoin = 10
maxPay = 10           // coins

// Drawing functions: all draw to the offscreen text display, text2,
// and leave it with arbitrary color and cursor position.
drawBun = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#E5C100FF"
	text2.print chars.inverseOn + chars.buttonCapLeft + "    " + 
	  chars.buttonCapRight + chars.inverseOff, ""
end function

drawSauce = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FFFFCC"
	text2.print " ~~~~ ", ""
end function

drawTomato = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FF0000"
	text2.print "=====", ""
end function

drawLettuce = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#88FF88"
	text2.print " wwwww", ""
end function

drawCheese = function(x,y)
	text2.column = x; text2.row = y
	text2.color = "#FFDF00FF"
	text2.print "------", ""
end function

// Food that gets cooked comes in three colors: [raw, cooked, burnt].
burgerColors = ["#D9807AFF", "#A36100FF", "#5A4A40FF"]
chickenColors = ["#E7D8B2FF", "#D9A040FF", "#5A4A40FF"]
nuggetColors = ["#AB7B35FF", "#E08A20FF", "#5A4A40FF"]
friesColors = ["#EACA00FF", "#E89A00FF", "#5A4A40FF"]

drawBurger = function(x,y,doneness=0)
	text2.column = x; text2.row = y
	text2.color = burgerColors[doneness]
	text2.print "######", ""
end function

drawChicken = function(x,y,doneness=0)
	text2.column = x; text2.row = y
	text2.color = chickenColors[doneness]
	text2.print "******", ""
end function

drawNuggets = function(x,y,doneness=0)
	text2.row = y + 2
	text2.color = nuggetColors[doneness]
	text2.column = x; text2.print "  *  "
	text2.column = x; text2.print " * * "
	text2.column = x; text2.print "* * *", ""
end function

drawFries = function(x,y,doneness=0)
	text2.row = y + 2
	text2.color = friesColors[doneness]
	text2.column = x; text2.print "|||||"
	text2.column = x; text2.print "|||||"
	text2.column = x; text2.print "|||||", ""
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
Item.arrived = function
	return self.x == self.targetX and self.y == self.targetY
end function

// Food: an item that needs cooking.
Food = new Item
Food.cookTime = 0  // seconds cooked so far
Food.doneAt = 8    // cooked after this many seconds...
Food.burntAt = 18  // ...and burnt after this many
Food.doneness = function
	if self.cookTime >= self.burntAt then return BURNT
	if self.cookTime >= self.doneAt then return COOKED
	return RAW
end function
Food.draw = function
	self.drawFunc self.x, self.y, self.doneness
end function

Station = {}
selectedStation = null
Station.isSelected = function
	return refEquals(selectedStation, self)
end function
Station.select = function; outer.selectedStation = self; end function
Station.handleKey = function(k); end function
Station.draw = function(x,y); end function
Station.update = function(dt); end function

// Cooker: a station with four slots, each of which can cook one item.
// (Each cooker needs its own items and slotPos lists.)
Cooker = new Station
Cooker.items = null    // item in each slot, or null
Cooker.slotPos = null  // [x,y] of the burner/basket; the item sits just above
Cooker.update = function(dt)
	for item in self.items
		if not item then continue
		if item.arrived then item.cookTime += dt
		item.update
	end for
end function
// If k is 1-4, send what's in that slot to the assembly station.  (It stays
// put if there's no room for it.)
Cooker.sendSlot = function(k)
	i = "1234".indexOf(k)
	if i == null or not self.items[i] then return
	if assembly.add(self.items[i]) then self.items[i] = null
end function
// Return a new raw item for the given hot key, or null if it isn't one.
Cooker.makeFood = function(k); return null; end function
// Keys: a food's hot key starts cooking it; 1-4 sends that slot to assembly;
// X and then 1-4 throws out what's in that slot.
Cooker.trashing = false  // true after X, while we wait for a slot number
Cooker.handleKey = function(k)
	if self.trashing then
		i = "1234".indexOf(k)
		if i != null then self.items[i] = null
		self.trashing = false
	else if k == "x" then
		self.trashing = true
		return  // (stay selected, for the slot number)
	else
		newItem = self.makeFood(k)
		if newItem then self.addItem newItem
		self.sendSlot k
	end if
	assembly.select
end function
Cooker.drawTitle = function(title, x, y)
	if self.trashing then title = "trash which?"
	drawLabel title, x, y, assembly.isSelected, self.isSelected
end function
// Draw a label like "1. burger" for slot i, if it's in use, plus a
// checked box when the food is cooked, or a crossed one when it's burnt.
Cooker.drawSlotLabel = function(i, x, y)
	item = self.items[i]
	if not item then return
	drawLabel str(i+1) + ". " + item.name + " ", x, y, self.isSelected
	if item.doneness == COOKED then
		text2.color = "#88FF88"
		text2.print chars.checkedBox, ""
	else if item.doneness == BURNT then
		text2.color = "#FF6666"
		text2.print chars.boxWithX, ""
	end if
end function
// Send an item to the first empty slot.  Return false if there isn't one.
Cooker.addItem = function(newItem)
	for i in self.items.indexes
		if self.items[i] then continue
		newItem.targetX = self.slotPos[i][0]
		newItem.targetY = self.slotPos[i][1] + 1
		self.items[i] = newItem
		return true
	end for
	return false
end function

grill = new Cooker
grill.items = [null]*4
grill.slotPos = [[0,0]] * 4
grill.draw = function(x,y)
	self.drawTitle "grill", x-2, y
	for i in self.items.indexes
		bx = x - 3
		by = y - 3 - 4 * i
		self.slotPos[i] = [bx, by]
		text2.color = color.gray
		text2.column = bx; text2.row = by
		text2.print "'""'""'"""
		if not self.items[i] then continue
		self.items[i].draw
		self.drawSlotLabel i, bx, by - 1
	end for
end function

grill.makeFood = function(k)
	if k == "b" then return Food.Make("burger", @drawBurger, 60, 23)
	if k == "c" then return Food.Make("chicken", @drawChicken, 60, 20)
	return null
end function

fryer = new Cooker
fryer.items = [null]*4
fryer.slotPos = [[0,0]] * 4
fryer.draw = function(x,y)
	self.drawTitle "fryer", x-2, y
	for i in self.items.indexes
		bx = x - 11 + 13 * (i%2)
		by = y - 5 - 6 * floor(i/2)
		self.slotPos[i] = [bx, by]
		text2.color = color.gray
		text2.column = bx - 1; text2.row = by
		text2.print "\_____/", ""
		if not self.items[i] then continue
		self.items[i].draw
		self.drawSlotLabel i, bx - 1, by - 1
	end for
end function

fryer.makeFood = function(k)
	if k == "n" then return Food.Make("nuggets", @drawNuggets, 61, 15)
	if k == "f" then return Food.Make("fries", @drawFries, 60, 10)
	return null
end function

assembly = new Station
assembly.centerX = 38
assembly.stack = []      // the sandwich, bottom to top
assembly.nuggets = null  // side orders, next to the sandwich
assembly.fries = null
// Add an item to the meal: nuggets and fries on the side, anything else on
// top of the sandwich.  Return false if there's no room for it (we already
// have that side, or the sandwich is too tall).
assembly.add = function(item)
	if item.name == "nuggets" then
		if self.nuggets then return false
		self.nuggets = item
	else if item.name == "fries" then
		if self.fries then return false
		self.fries = item
	else
		if self.stack.len > 8 then return false
		self.stack.push item
	end if
	self.arrange
	return true
end function
// Remove the whole meal.
assembly.clear = function
	self.stack = []
	self.nuggets = null
	self.fries = null
end function
// Everything in the meal, as one list.
assembly.allItems = function
	result = self.stack[:]
	if self.nuggets then result.push self.nuggets
	if self.fries then result.push self.fries
	return result
end function
// Line up the sandwich, nuggets and fries (whichever we have) in a row,
// centered as a group.  Items slide to their new places.
assembly.arrange = function
	gap = 2
	width = -gap
	if self.stack then width += 6 + gap
	if self.nuggets then width += 5 + gap
	if self.fries then width += 5 + gap
	x = self.centerX - floor(width / 2)
	if self.stack then
		for i in self.stack.indexes
			self.stack[i].targetX = x
			self.stack[i].targetY = i
		end for
		x += 6 + gap
	end if
	for item in [self.nuggets, self.fries]
		if not item then continue
		item.targetX = x
		item.targetY = 0
		x += 5 + gap
	end for
end function
assembly.handleKey = function(k)
	if k == "g" then
		grill.select
	else if k == "f" then
		fryer.select
	else if k == "x" then
		self.clear
	else if "1234".indexOf(k) != null and self.allItems then
		if tickets.deliver("1234".indexOf(k), self.allItems) then self.clear
	end if
	newItem = null
	if k == "l" then newItem = Item.Make("lettuce", @drawLettuce, 50, 4)
	if k == "b" then newItem = Item.Make("bun", @drawBun, 50, 1)
	if k == "t" then newItem = Item.Make("tomato", @drawTomato, 60, 4)
	if k == "s" then newItem = Item.Make("sauce", @drawSauce, 60, 1)
	if newItem then self.add newItem
end function

assembly.draw = function(x,y)
	drawLabel "assembly", x-4, y, not self.isSelected, self.isSelected	
	for item in self.allItems
		item.draw
	end for
end function

assembly.update = function(dt)
	for item in self.allItems
		item.update
	end for
end function

// Order: what a customer wants.  Each one has something in it.
Order = {}
Order.patty = null    // "burger", "chicken", or null for no sandwich
Order.toppings = null // list of "lettuce", "tomato", "sauce" (any may be missing)
Order.nuggets = false
Order.fries = false
Order.waited = 0      // seconds since it was placed
Order.patience = 45   // seconds before the customer gets impatient...
Order.latePeriod = 10 // ...and then a point is lost each time this many pass
Order.isLate = function
	return self.waited > self.patience
end function
Order.latePenalty = function
	return max(0, floor((self.waited - self.patience) / self.latePeriod))
end function
Order.Random = function
	order = new self
	order.toppings = []
	if rnd < 0.8 then
		if rnd < 0.6 then order.patty = "burger" else order.patty = "chicken"
		for topping in ["lettuce", "tomato", "sauce"]
			if rnd < 0.6 then order.toppings.push topping
		end for
		order.fries = rnd < 0.6
		order.nuggets = rnd < 0.05  // (rare with a sandwich)
	else
		order.nuggets = rnd < 0.75
		order.fries = not order.nuggets or rnd < 0.5
	end if
	return order
end function
// The order as it appears on the ticket: a list of lines, like
// ["Burger LTS", "Fries"].
Order.lines = function
	result = []
	if self.patty then
		line = self.patty[0].upper + self.patty[1:]
		if self.toppings then line += " "
		for topping in self.toppings
			line += topping[0].upper
		end for
		result.push line
	end if
	if self.nuggets then result.push "Nuggets"
	if self.fries then result.push "Fries"
	return result
end function

// The names of all the items in a perfect meal, buns included.
Order.itemNames = function
	result = []
	if self.patty then result = ["bun", self.patty] + self.toppings + ["bun"]
	if self.nuggets then result.push "nuggets"
	if self.fries then result.push "fries"
	return result
end function

// Judge a meal (a list of items, with the sandwich from bottom to top)
// against an order.  Return a map with the customer's comment (at most 14
// characters, to fit where the ticket was) and the points awarded:
//   10    perfect (fillings may be in any order, between two buns)
//   9     everything's there, but the buns aren't on the outside
//   9-3   something's missing: 9 for one item, and 2 less for each other
//         one (a missing patty counts as three items)
//   3-1   something's extra, burnt or raw: 3 for one item, 1 less for each
//         other one
//   1     nothing they ordered is there (a bun doesn't count)
judgeMeal = function(order, meal)
	reaction = function(points, comments)
		return {"points": points, "comment": comments[floor(rnd * comments.len)]}
	end function
	
	// Compare what we got to what was ordered.
	missing = order.itemNames
	layers = []  // names of the items in the sandwich
	extra = 0; raw = 0; burnt = 0; gotSomething = false
	for item in meal
		if item.name != "nuggets" and item.name != "fries" then layers.push item.name
		i = missing.indexOf(item.name)
		if i == null then
			extra += 1
		else
			missing.remove i
			if item.name != "bun" then gotSomething = true
		end if
		if item isa Food then
			if item.doneness == RAW then raw += 1
			if item.doneness == BURNT then burnt += 1
		end if
	end for
	
	if not gotSomething then return reaction(1, ["Wrong order!", "Not mine!"])
	
	bad = extra + raw + burnt
	if bad then
		points = max(1, 4 - bad)
		if raw and not burnt and not extra then return reaction(points, ["It's raw!", "Raw?! Yuck!"])
		return reaction(points, ["Yuck!", "Yeech!"])
	end if
	
	if missing then
		if order.patty and missing.indexOf(order.patty) != null then
			points = max(3, 11 - 2 * (missing.len + 2))
			return reaction(points, ["No " + order.patty + "?"])
		end if
		if missing.len == 1 then return reaction(9, ["Not Bad!", "OK!"])
		return reaction(max(3, 11 - 2 * missing.len), ["Skimpy!", "That's it?"])
	end if
	
	if layers and (layers[0] != "bun" or layers[-1] != "bun") then
		return reaction(9, ["Not Bad!", "OK!"])
	end if
	return reaction(10, ["Yum!", "Great!", "Perfect!"])
end function

// Tickets: the orders waiting to be filled.  Each keeps its slot (and so its
// number and place on the screen) until it's done.
tickets = {}
tickets.orders = [null]*4
tickets.reactions = [null]*4  // customer's reaction, shown where the ticket was
tickets.reactionTime = 2      // seconds to show it
tickets.startInterval = 15  // seconds between orders, at the start...
tickets.endInterval = 6     // ...and at the end of the shift
tickets.nextIn = 1          // seconds until the next one
tickets.interval = function
	progress = 1 - timeLeft / shiftLength
	return self.startInterval + (self.endInterval - self.startInterval) * progress
end function
// Serve a meal (list of items) to the given ticket.  Return false if there's
// no order there.
tickets.deliver = function(i, meal)
	if not self.orders[i] then return false
	reaction = judgeMeal(self.orders[i], meal)
	penalty = self.orders[i].latePenalty
	if penalty then
		if reaction.points == 10 then reaction.comment = "Finally!"
		reaction.points = max(1, reaction.points - penalty)
	end if
	reaction.timeLeft = self.reactionTime
	self.reactions[i] = reaction
	self.orders[i] = null
	outer.score += reaction.points
	return true
end function
tickets.update = function(dt)
	for i in self.reactions.indexes
		if not self.reactions[i] then continue
		self.reactions[i].timeLeft -= dt
		if self.reactions[i].timeLeft <= 0 then self.reactions[i] = null
	end for
	for order in self.orders
		if order then order.waited += dt
	end for
	self.nextIn -= dt
	if self.nextIn > 0 then return
	self.nextIn = self.interval
	for i in self.orders.indexes
		if self.orders[i] or self.reactions[i] then continue
		self.orders[i] = Order.Random
		return
	end for
end function
tickets.draw = function(x,y)
	for i in self.orders.indexes
		row = y - 5 * i
		if self.reactions[i] then self.drawReaction self.reactions[i], x, row
		order = self.orders[i]
		if not order then continue
		drawLabel "Ticket ", x, row
		drawLabel str(i+1) + ":", x + 7, row, assembly.isSelected
		if order.isLate then
			text2.color = "#FF6666"
			text2.print " !", ""
		end if
		text2.color = "#FFFFCC"
		for line in order.lines
			row -= 1
			text2.column = x; text2.row = row
			text2.print line, ""
		end for
	end for
end function

tickets.drawReaction = function(reaction, x, y)
	if reaction.points >= 9 then
		text2.color = "#88FF88"
	else if reaction.points > 3 then
		text2.color = "#FFFF00"
	else
		text2.color = "#FF6666"
	end if
	text2.column = x; text2.row = y
	text2.print reaction.comment, ""
	text2.column = x; text2.row = y - 1
	text2.print "+" + reaction.points, ""
end function

drawStatus = function(x,y)
	secs = ceil(max(0, timeLeft))
	secStr = str(secs % 60)
	if secStr.len < 2 then secStr = "0" + secStr
	drawLabel "Shift " + floor(secs / 60) + ":" + secStr, x, y
	drawLabel "Score " + score, x, y - 1
end function

// How many coins the player has earned.
calcPay = function
	return min(maxPay, floor(score / pointsPerCoin))
end function

// Closing screen: show the score and pay, and wait for a key.
showResults = function
	pay = calcPay
	if pay >= maxPay then
		comment = "The customers want to know your name.  Top pay!"
	else if pay >= 6 then
		comment = "Not bad!  Hardly anybody complained."
	else if pay >= 1 then
		comment = "Well, nobody died.  Probably."
	else
		comment = "You're lucky we're not charging you for the food."
	end if
	coins = " coin" + "s" * (pay != 1)
	text.clear
	text.row = 17
	lines = ["YOUR SHIFT IS OVER!", "", "Score: " + score, 
	  "Your pay: " + pay + coins, "", comment, "", ""]
	for i in lines.indexes
		line = lines[i]
		text.color = "#C8C8FFFF"
		if i == 0 or i == 3 then text.color = "#FFFF00"
		textUtil.printCenteredAt 34, text.row, line
	end for
	// Ignore any keys still being mashed as the shift ended.
	wait 2
	key.clear
	textUtil.printCenteredAt 34, text.row, "[Press any key.]"
	key.get
end function

drawAll = function
	tickets.draw 0, 24
	drawStatus 0, 2
	drawLabel "x:trash", 50, 7, true
	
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
	y = 3
	drawLabel "tomato", x, y, assembly.isSelected
	drawTomato x, y+1
	y = 0
	drawLabel "sauce", x, y, assembly.isSelected
	drawSauce x, y+1
	y = 3; x = 50
	drawLabel "lettuce", x, y, assembly.isSelected
	drawLettuce x, y+1
	y = 0
	drawLabel "bun", x+1, y, assembly.isSelected
	drawBun x, y+1
	
	// grill
	x = 18; y = 23
	grill.draw x, y
	
	// fryer
	x = 46; y = 23
	fryer.draw x, y
	
	// assembly station
	x = assembly.centerX; y = 9
	assembly.draw x, y
end function

// Get ready for a new shift, whatever state the last one ended in.
reset = function
	outer.timeLeft = shiftLength
	outer.score = 0
	for cooker in [grill, fryer]
		cooker.items = [null]*4
		cooker.trashing = false
	end for
	assembly.clear
	tickets.orders = [null]*4
	tickets.reactions = [null]*4
	tickets.nextIn = 1
	assembly.select
end function

swapAndDraw = function
	drawAll
	textDisplays.push textDisplays.pull
	globals.text = textDisplays[0]
	outer.text2 = textDisplays[1]
	text.install 3
	text2.clear
end function

play = function
	"Play one shift, from start to finish.  Return the pay earned, in coins.  " +
	"We draw on text displays of our own, and put the usual one back when " +
	"we're done, with whatever was on it."
	oldText = text
	outer.textDisplays = [TextDisplay.Make, TextDisplay.Make]
	outer.text2 = textDisplays[1]
	for td in textDisplays
		td.clear
	end for
	reset
	key.clear
	swapAndDraw
	lastTime = time
	while timeLeft > 0  // (Esc ends the shift early)
		wait 0.1
		swapAndDraw
		if key.available then
			k = key.get
			if k == char(27) then break
			selectedStation.handleKey k
		end if
		now = time
		dt = now - lastTime
		lastTime = now
		outer.timeLeft -= dt
		grill.update dt
		fryer.update dt
		assembly.update dt
		tickets.update dt
	end while
	showResults
	key.clear
	globals.text = oldText
	text.install 3
	return calcPay
end function

if locals == globals then
	clear
	print "You earned: " + play
end if
