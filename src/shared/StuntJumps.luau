--[[
	StuntJumps: the big ramps around the county. x, y, z is where the ramp starts, yaw is the way you drive up it.
	The places were found by flying a car from every corner of the map: clear run-up, something to jump over, room to land.
]]
local rad = math.rad
local Jumps = {}
Jumps.width, Jumps.length, Jumps.height = 26, 48, 14
Jumps.pay = 5000 -- the first time
Jumps.allPay = 100000 -- for the last one that was missing, together with a rare paint
Jumps.allPaint = "Holo"
Jumps.least = 80 -- studs from the edge of the ramp to where it counts as a landing

Jumps.list = {
	{ id = "river", name = "River Run", x = 430, y = 0.5, z = 870, yaw = 340 },
	{ id = "row", name = "Garage Row Drop", x = 566, y = 22.5, z = 60, yaw = 280 },
	{ id = "maple", name = "Over the Neighbours", x = -171, y = 0.5, z = -633, yaw = 285 },
	{ id = "yard", name = "Front Yard Flight", x = -482, y = -0.3, z = -624, yaw = 219 },
	{ id = "palm", name = "Palm Strip Leap", x = -1119, y = 1.1, z = -146, yaw = 210 },
	{ id = "dust", name = "Dustbowl Dive", x = 1170, y = 6.1, z = 197, yaw = 94 },
	{ id = "creek", name = "Dry Creek Cannon", x = 1854, y = 6, z = 1204, yaw = 285 },
	{ id = "switch", name = "Switchback Shortcut", x = 467, y = 30.9, z = -833, yaw = 40 },
	{ id = "ridge", name = "Rattlesnake Ridge", x = 2726, y = 27.9, z = 384, yaw = 105 },
	{ id = "clinic", name = "House Call", x = 1800, y = 11.4, z = 325, yaw = 20 },
	{ id = "north", name = "North Face", x = 209, y = 17.9, z = -1179, yaw = 225 },
	{ id = "water", name = "Long Water", x = 952, y = 2.3, z = 1034, yaw = 230 },
}

-- the ramp of the very first minute. It stands across Route 18 for one new driver only and is on no list
Jumps.getaway = { id = "getaway", name = "The Getaway", x = -1211, y = 0.1, z = -440, yaw = 180, width = 40, hidden = true }
Jumps.getaway.base = CFrame.new(Jumps.getaway.x, Jumps.getaway.y, Jumps.getaway.z) * CFrame.Angles(0, rad(Jumps.getaway.yaw), 0)
Jumps.getaway.lip = Jumps.getaway.base * CFrame.new(0, Jumps.height, -Jumps.length)

for _, j in Jumps.list do
	Jumps[j.id] = j
	j.base = CFrame.new(j.x, j.y, j.z) * CFrame.Angles(0, rad(j.yaw), 0)
	j.lip = j.base * CFrame.new(0, Jumps.height, -Jumps.length) -- the edge, looking the way you fly
end

function Jumps.count(done: any): number
	local n = 0
	for _, j in Jumps.list do
		if done and done[j.id] then
			n += 1
		end
	end
	return n
end

return Jumps
