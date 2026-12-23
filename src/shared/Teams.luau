--[[
	Teams: the four jobs. Every team has its own levels, and each level can unlock something.
]]
local rgb = Color3.fromRGB
local Teams = {}

Teams.order = { "Street", "Police", "Rescue", "Tow" }
Teams.MaxLevel = 20

Teams.list = {
	Street = {
		name = "Street Crew", short = "STREET", color = rgb(255, 176, 32),
		pitch = "Boost hot cars, lose the cops, fill your garage.",
		vehicles = {},
		unlocks = {
			{ 1, "Tier 1 and 2 hot cars" }, { 2, "Sidearm at The Loadout" }, { 3, "Tier 3 hot cars" }, { 4, "Compact SMG at The Loadout" },
			{ 5, "Tier 4 hot cars" }, { 7, "Pump shotgun at The Loadout" }, { 9, "Tier 5 hot cars and Fort 18" }, { 12, "Ghost plates: heat fades 25% faster" }, { 16, "Silver tongue: payouts up 10%" },
		},
	},
	Police = {
		name = "County Police", short = "POLICE", color = rgb(70, 140, 255),
		pitch = "Clock in, chase runners, bring the cars back.",
		vehicles = {
			{ id = "Regent", level = 1, name = "Regent Patrol" }, { id = "Takt", level = 2, name = "Takt Patrol" }, { id = "Warden", level = 4, name = "Warden Utility" },
			{ id = "Vandal", level = 6, name = "Vandal Interceptor" }, { id = "Falce", level = 10, name = "Falce Pursuit" },
		},
		look = { paint = rgb(20, 26, 44), livery = true, bar = "police" },
		gear = { { "Taser", 1 }, { "Pistol", 1 }, { "Shotgun", 4 }, { "Rifle", 7 } },
		unlocks = {
			{ 1, "Regent Patrol, taser and sidearm" }, { 2, "Takt Patrol" }, { 4, "Warden Utility and shotgun" }, { 6, "Vandal Interceptor" }, { 7, "Patrol rifle" }, { 10, "Falce Pursuit" }, { 14, "Bust range up 20%" },
		},
	},
	Rescue = {
		name = "Rescue 18", short = "RESCUE", color = rgb(255, 104, 60),
		pitch = "Put out fires, patch people up, race the clock.",
		vehicles = { { id = "Medic", level = 1, name = "Medic 18" }, { id = "Engine", level = 2, name = "Engine 18" }, { id = "Warden", level = 6, name = "Rapid Warden", paint = rgb(200, 30, 24) } },
		look = { bar = "rescue" },
		gear = { { "Medkit", 1 }, { "Hose", 1 } },
		unlocks = { { 1, "Medic 18, medkit and hose" }, { 2, "Engine 18" }, { 4, "Hose works 25% faster" }, { 6, "Rapid Warden" }, { 9, "Medkit works 25% faster" }, { 13, "Call pay up 15%" } },
	},
	Tow = {
		name = "Rustport Towing", short = "TOW", color = rgb(250, 200, 40),
		pitch = "Hook it, haul it, get paid by the mile.",
		vehicles = { { id = "Hauler", level = 1, name = "Hauler" }, { id = "Hauler", level = 5, name = "Hauler Black", paint = rgb(24, 26, 32), accent = rgb(250, 180, 30) } },
		look = { bar = "amber" },
		gear = {},
		unlocks = { { 1, "Hauler" }, { 3, "Winch works twice as fast" }, { 5, "Hauler Black, 10% faster" }, { 8, "Tow pay up 15%" }, { 12, "Tow pay up 30%" } },
	},
}

-- experience needed to go from this level to the next one
function Teams.need(level: number): number
	return math.floor(300 * level ^ 1.45 / 10) * 10
end

-- total experience to level, what is left over, and what the next level needs
function Teams.level(xp: number): (number, number, number)
	local left, level = xp or 0, 1
	while level < Teams.MaxLevel and left >= Teams.need(level) do
		left -= Teams.need(level)
		level += 1
	end
	return level, left, Teams.need(level)
end

-- highest hot car tier a street level may boost
function Teams.tier(level: number): number
	return level >= 9 and 5 or level >= 5 and 4 or level >= 3 and 3 or 2
end

return Teams
