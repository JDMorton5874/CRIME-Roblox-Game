--[[
	Teams: the four jobs. Every team starts with a kit, has its own levels, and gets more to work with as it goes up.
	gear is { item, level } and comes for free. vest is { level, extra health }.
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
		gear = { { "Pistol", 1 }, { "Door", 1 }, { "Smoke", 3 }, { "Spikes", 6 } },
		vest = { { 8, 25 }, { 18, 50 } },
		unlocks = {
			{ 1, "Sidearm and car door shield" }, { 1, "Tier 1 and 2 hot cars" }, { 3, "Tier 3 hot cars" }, { 3, "Smoke can" }, { 4, "Compact SMG at The Loadout" },
			{ 5, "Tier 4 hot cars" }, { 6, "Spike strip" }, { 7, "Pump shotgun at The Loadout" }, { 8, "Vest: 25 more health" }, { 9, "Tier 5 hot cars and Fort 18" }, { 10, "Assault rifle at The Loadout" },
			{ 12, "Ghost plates: heat fades 25% faster" }, { 16, "Silver tongue: payouts up 10%" }, { 18, "Heavy vest: 50 more health" },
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
		gear = { { "Pistol", 1 }, { "Taser", 1 }, { "Shield", 1 }, { "Spikes", 3 }, { "Shotgun", 4 }, { "Rifle", 7 }, { "Marksman", 12 }, { "HeavyShield", 16 } },
		vest = { { 5, 25 }, { 13, 50 } },
		unlocks = {
			{ 1, "Sidearm, taser and riot shield" }, { 1, "Regent Patrol" }, { 2, "Takt Patrol" }, { 3, "Spike strip" }, { 4, "Warden Utility and shotgun" }, { 5, "Vest: 25 more health" }, { 6, "Vandal Interceptor" },
			{ 7, "Assault rifle" }, { 10, "Falce Pursuit" }, { 12, "Marksman rifle" }, { 13, "Heavy vest: 50 more health" }, { 14, "Bust range up 20%" }, { 16, "Ballistic shield" },
		},
	},
	Rescue = {
		name = "Rescue 18", short = "RESCUE", color = rgb(255, 104, 60),
		pitch = "Fires, lost hikers and air drops in the desert.",
		vehicles = {
			{ id = "Medic", level = 1, name = "Medic 18" }, { id = "Dune", level = 1, name = "Desert Dune", paint = rgb(240, 240, 236), accent = rgb(232, 74, 30) }, { id = "Engine", level = 2, name = "Engine 18" },
			{ id = "Nomad", level = 4, name = "Supply Nomad", paint = rgb(196, 168, 120), accent = rgb(226, 214, 186) }, { id = "Warden", level = 6, name = "Rapid Warden", paint = rgb(200, 30, 24) },
		},
		look = { bar = "rescue" },
		gear = { { "Medkit", 1 }, { "Hose", 1 }, { "Flare", 1 } },
		vest = { { 8, 25 } },
		unlocks = {
			{ 1, "Medkit, hose and flares" }, { 1, "Medic 18 and Desert Dune" }, { 2, "Engine 18" }, { 4, "Supply Nomad: 40% more for air drops" }, { 4, "Flares call in supplies" }, { 4, "Hose works 25% faster" }, { 6, "Rapid Warden" },
			{ 8, "Vest: 25 more health" }, { 9, "Patients are treated twice as fast" }, { 13, "Call pay up 15%" },
		},
	},
	Tow = {
		name = "County Works", short = "WORKS", color = rgb(250, 200, 40),
		pitch = "Fix stoplights, haul wrecks, keep the county running.",
		vehicles = { { id = "Hauler", level = 1, name = "Hauler" }, { id = "Lifter", level = 1, name = "Lifter", paint = rgb(244, 244, 240), accent = rgb(250, 180, 30) }, { id = "Hauler", level = 5, name = "Hauler Black", paint = rgb(24, 26, 32), accent = rgb(250, 180, 30) } },
		look = { bar = "amber" },
		gear = { { "Toolkit", 1 }, { "Cones", 1 } },
		vest = { { 8, 25 } },
		unlocks = {
			{ 1, "Toolkit and road cones" }, { 1, "Hauler and Lifter" }, { 3, "Winch works twice as fast" }, { 4, "Power tools: fewer steps per repair" }, { 5, "Hauler Black, 10% faster" }, { 8, "All pay up 15%" }, { 8, "Vest: 25 more health" }, { 12, "All pay up 30%" },
		},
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

-- extra health from the vest at this level
function Teams.vest(team: string, level: number): number
	local extra = 0
	for _, v in Teams.list[team].vest or {} do
		if level >= v[1] then
			extra = v[2]
		end
	end
	return extra
end

return Teams
