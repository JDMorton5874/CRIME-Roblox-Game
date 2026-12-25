--[[
	Art: every picture of the interface. All of it was made for this game: the icons are models rendered in Blender, the rest
	is drawn by tools/ui. Names with a capital letter are icons, small names are white symbols that take any color.
]]
local function id(n: number): string
	return "rbxassetid://" .. n
end

local Art = {
	tab = id(90886794184141), -- the leaning sign, stretch it with Art.slice
	lane = id(110025498045157), -- painted dashes, one tile is 4 to 1
	dots = id(120981794657342), -- print dots that fade away from the upper right corner
	stripes = id(89951207386948), -- one tile
	glow = id(112253802262062),
	rays = id(91402360102008),
	dial = id(73562547061870), arc = id(77728695746244), needle = id(84752463343838), -- the rev counter: from 135 degrees, 270 around
	logo = id(94472846837705),
	road = id(100212841909927), -- 16 to 9, the horizon is at 0.52
	wall = id(78971581354608), -- 4 to 7
	slice = Rect.new(60, 55, 196, 57), -- cut in the middle: ends that touch the edge of the picture come out wrong when small
	tall = 112,
}

local sheets = {
	{ image = id(94928276635684), cell = 170, wide = 6, names = "Hot Missions Today Garage Jobs Mechanic Mastery LayLow Kit Map Teams Shop More Radio Dispatch Backup Messages Cash Print Lock Star Settings Daily Race Codes Parcel Watch Key Target Home Wheel Cuffs Repair Medic Truck Engine" },
	{ image = id(129641477485136), cell = 170, wide = 6, names = "Signal Nitro Phone Door Horn Gold Silver Bronze Check Alert Atm" },
	{ image = id(102416826474565), cell = 128, wide = 8, names = "left right hazard low high x back check gas brake drift nitro exit siren horn lock star staroff skip power plus pin gear eye flag people clock wrench nav dot music down" },
}
local places = {}
for _, s in sheets do
	for i, name in string.split(s.names, " ") do
		places[name] = { s.image, Vector2.new((i - 1) % s.wide, (i - 1) // s.wide) * s.cell, Vector2.new(s.cell, s.cell) }
	end
end

-- puts an icon or a symbol into an image label
function Art.show(label: any, name: string)
	local p = places[name] or places.dot
	label.Image, label.ImageRectOffset, label.ImageRectSize = p[1], p[2], p[3]
end
function Art.has(name: any): boolean
	return places[name] ~= nil
end

-- what should be there before the first window opens
function Art.all(): { string }
	local list = {}
	for _, s in sheets do
		table.insert(list, s.image)
	end
	for _, v in Art do
		if type(v) == "string" then
			table.insert(list, v)
		end
	end
	return list
end

return Art
