--[[
	Races: five time trials. The checkpoints come straight from the road network.
	gold is the time in seconds to beat in a class D car; faster classes have to be faster.
]]
local Map = require(script.Parent.MapData)
local V3 = Vector3.new

local function nodes(...)
	local t = {}
	for _, id in { ... } do
		local n = Map.Nodes[id]
		table.insert(t, V3(n[1], n[3] or 0, n[2]))
	end
	return t
end

local Races = {}
Races.pace = { D = 1, C = 0.9, B = 0.8, A = 0.71, S = 0.64 } -- share of the class D time
Races.medals = { { "Gold", 1, 15000 }, { "Silver", 1.18, 8000 }, { "Bronze", 1.45, 4000 } }

Races.list = {
	{
		id = "Route18", name = "Route 18", blurb = "One full lap of the ring.", gold = 62, radius = 62, x = -1195, y = 0, z = 60, yaw = 180,
		points = nodes("R25", "R24", "R23", "R22", "R21", "R20", "R19", "R18", "R17", "R16", "R15", "R14", "R13", "R12", "R11", "R10", "R9", "R8", "R7", "R6", "R5", "R4", "R3", "R2", "R1", "R27", "R26"),
	},
	{
		id = "Switchback", name = "Switchback Climb", blurb = "Up the mountain to the lookout tower.", gold = 22, radius = 44, x = 452, y = 34, z = -1000, yaw = -14,
		points = nodes("M1", "M2", "M3", "M4", "M5"),
	},
	{
		id = "QuarterMile", name = "Quarter Mile", blurb = "Straight line. No excuses.", gold = 8, radius = 50, x = 1440, y = 6, z = 690, yaw = 180,
		points = { V3(1440, 6, 1020), V3(1440, 6, 1340) },
	},
	{
		id = "Downtown", name = "Downtown Dash", blurb = "Ten corners through the city.", gold = 42, radius = 40, x = -800, y = 0, z = 6, yaw = -90,
		points = nodes("C33", "C43", "C53", "C52", "C42", "C41", "C31", "C32", "C22", "C23"),
	},
	{
		id = "Rattlesnake", name = "Rattlesnake Rally", blurb = "One lap around the deep desert.", gold = 53, radius = 60, x = 1685, y = 7.8, z = 520, yaw = -14,
		points = nodes("B1", "B2", "B3", "B4", "B5", "B6", "B7", "B8", "B9", "B1"),
	},
}
for _, r in Races.list do
	Races[r.id] = r
end

-- time needed for a medal (1 gold, 2 silver, 3 bronze) in this class
function Races.time(race: any, medal: number, class: string): number
	return math.floor(race.gold * Races.pace[class] * Races.medals[medal][2] * 10 + 0.5) / 10
end

return Races
