--[[
	Crunch: what a crash sounds like. It is put together from real recordings in layers, the way films do it: a knock of
	bodywork, a car being crushed, the weight behind it, glass, metal that tears, and loose parts that roll away a moment
	later. How hard the hit was decides which layers are there and how loud, what was hit adds its own (a tree splits, a
	lamp post rings).
	Every car has a voice of its own: how thick its metal is, how deep it sounds, and its own favorites among the takes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Impact = require(ReplicatedStorage.Shared.Impact)
local Audio = require(script.Parent.Audio)

local Crunch = {}
local rng = Random.new()

-- pitch: heavier cars sound lower. deep: how much weight is heard. thud, crush: which recordings
local shells = {
	tin = { pitch = 1.13, deep = 0.55, thud = "panelThin", dent = "dent", crush = { "crushBright", "crush" } }, -- small cars
	steel = { pitch = 0.97, deep = 1, thud = "panel", dent = "dent", crush = { "crush", "crushBright" } }, -- sedans and muscle cars
	carbon = { pitch = 1.08, deep = 0.75, thud = "panelThin", dent = "dent", crush = { "crushBright", "crushBright" } }, -- exotics
	heavy = { pitch = 0.83, deep = 1.25, thud = "panelThick", dent = "dentDeep", crush = { "crushDeep", "crush" } }, -- trucks and vans
	plate = { pitch = 0.7, deep = 1.6, thud = "panelThick", dent = "dentDeep", crush = { "crushDeep", "crushDeep" } }, -- armor
}
local made = {
	Pocket = "tin", Kitsune = "tin", Raiju = "tin", Regent = "steel", Takt = "steel", Vandal = "steel", Hush = "steel", Widowmaker = "steel",
	Tangent = "carbon", Falce = "carbon", Notturna = "carbon", Grit = "heavy", Warden = "heavy", Dune = "heavy", Slab = "heavy", Parcel = "heavy",
	Engine = "plate", Medic = "heavy", Lifter = "heavy", Nomad = "plate", Hauler = "heavy", Bulwark = "plate",
}

type Voice = { shell: any, pitch: number, own: number, low: number, high: number }
local voices: { [string]: Voice } = {}
local function voiceOf(model: Model?): Voice
	local id = model and model:GetAttribute("CarId") or "?"
	local v = voices[id]
	if not v then
		local n = 7
		for i = 1, #id do
			n = (n * 31 + id:byte(i)) % 99991
		end
		local shell = shells[made[id] or "steel"]
		v = { shell = shell, pitch = shell.pitch * (0.955 + (n % 90) / 1000), own = n % 7, low = (n % 11 - 5) * 0.6, high = (n % 13 - 6) * 0.7 }
		voices[id] = v
	end
	return v
end

local latest, busy = 0, 0 -- many crashes at once: the loud ones win

-- hard: the speed the hit took, see Impact. kind: what was hit. thing: its name. mine: it was your car
function Crunch.hit(model: Model?, at: Vector3, hard: number, kind: number?, thing: string?, mine: boolean?)
	local now = os.clock()
	if now - latest > 0.25 then
		busy = 0
	elseif not mine and hard < busy * 0.8 then
		return
	end
	latest, busy = now, math.max(busy, hard)
	local v = voiceOf(model)
	local shell = v.shell
	local k = math.clamp((hard - 12) / 118, 0.02, 1.25)
	local near = { min = mine and 42 or 22, range = 220 + 330 * math.min(k, 1), low = v.low, high = v.high, hit = true }
	local function lay(name: string, volume: number, wait: number?, pitch: number?, spread: number?)
		if volume > 0.03 then
			Audio.take(name, at, volume * (mine and 1 or 0.85), (pitch or 1) * v.pitch * (1 + rng:NextNumber(-1, 1) * (spread or 0.03)), near, v.own, wait)
		end
	end
	-- a tap is only a knock
	lay(shell.thud, 0.2 + 0.5 * math.min(k * 1.6, 1))
	if hard < 72 then
		lay(shell.dent, 0.16 + 0.5 * k, 0.015)
	end
	if hard > 32 then
		lay(shell.crush[1], 0.16 + 0.8 * k)
	end
	if hard > 42 then
		lay("boom", (0.06 + 0.72 * k) * shell.deep, 0, 0.94)
	end
	if hard > 92 then
		lay(shell.crush[2], 0.2 + 0.45 * k, rng:NextNumber(0.07, 0.12), 0.92)
		lay("tear", 0.1 + 0.32 * k, rng:NextNumber(0.1, 0.18))
	end
	if hard > 68 then
		lay("glass", 0.12 + 0.36 * k, 0.025, 1)
	end
	if hard > 78 then
		for i = 1, hard > 120 and 3 or hard > 98 and 2 or 1 do
			lay("debris", rng:NextNumber(0.16, 0.3), 0.18 + i * rng:NextNumber(0.16, 0.3), 1, 0.12)
		end
	end
	if hard > 130 then
		lay("rumble", 0.3, 0, 1)
	end
	if kind == Impact.POLE and hard > 24 then
		if thing and (thing:find("Trunk") or thing:find("Tree") or thing:find("Palm")) then
			lay("wood", 0.25 + 0.6 * k, 0.02, 0.86, 0.08)
		else
			lay("pole", 0.12 + 0.4 * k, 0, 0.8, 0.08)
		end
	end
end

-- the floor of a car hits the road after a flight. hard: 0 to 1
function Crunch.land(model: Model?, at: Vector3, hard: number)
	local v = voiceOf(model)
	Audio.take("bottom", at, 0.2 + 0.55 * hard, v.pitch * 0.95 * rng:NextNumber(0.95, 1.05), { min = 40, range = 200, low = v.low, high = v.high }, v.own)
	if hard > 0.5 then
		Audio.take(v.shell.thud, at, 0.4 * hard, v.pitch * 0.85, { min = 40, range = 200 }, v.own)
	end
end

-- a car blows up
function Crunch.blast(at: Vector3)
	local near = { min = 90, range = 1400, hit = true }
	local p = rng:NextNumber(0.94, 1.05)
	Audio.take("bang", at, 1, p, near)
	Audio.take("thunder", at, 0.95, p * 0.9, near)
	Audio.take("whoosh", at, 0.6, p, { min = 60, range = 700 }, nil, 0.05)
	Audio.take("crushDeep", at, 0.7, 0.9, { min = 50, range = 600 }, nil, 0.08)
	Audio.take("glass", at, 0.4, 0.95, { min = 40, range = 300 }, nil, 0.12)
	for i = 1, 3 do
		Audio.take("debris", at, rng:NextNumber(0.3, 0.5), rng:NextNumber(0.8, 1.1), { min = 30, range = 260 }, nil, 0.7 + i * rng:NextNumber(0.2, 0.4))
	end
end

return Crunch
