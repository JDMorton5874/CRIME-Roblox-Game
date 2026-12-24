--[[
	Gears: the gearbox, for the dial, the pull and the sound. Used for your own car and for everybody else's.
	Changing up is what it is in a real car: the engine lets go for a moment, the revs fall to what the next gear needs, and
	then it bites again. How long that takes depends on the box: a truck takes its time, paddles are over before you notice.
	It never hunts between two gears and it takes a break between two changes.
]]
local Gears = {}

-- ends: where each gear hands over to the next, as a part of the car's top speed. time: how long a change up takes.
-- dip: how much of the pull is gone meanwhile. blip: how much gas the engine gets when it changes down
local kinds = {
	auto = { ends = { 0.25, 0.43, 0.62, 0.82, 1.03 }, time = 0.34, dip = 0.6, blip = 0 },
	stick = { ends = { 0.27, 0.46, 0.65, 0.84, 1.03 }, time = 0.27, dip = 1, blip = 0.4 },
	paddle = { ends = { 0.25, 0.4, 0.55, 0.7, 0.86, 1.03 }, time = 0.14, dip = 1, blip = 0.6 },
	truck = { ends = { 0.17, 0.3, 0.45, 0.62, 0.81, 1.03 }, time = 0.46, dip = 1, blip = 0 },
	single = { ends = { 1.03 }, time = 0.1, dip = 0, blip = 0 },
}

-- pull: how much of the engine reaches the wheels right now, 0 to 1. bite: just after a change up it pulls a bit harder
export type Box = { kind: any, gear: number, rpm: number, wait: number, spin: number, pull: number, bite: number, t: number?, long: number, from: number, up: boolean, changed: string? }

function Gears.new(kind: string?): Box
	return { kind = kinds[kind or "auto"] or kinds.auto, gear = 1, rpm = 0, wait = 0, spin = 0, pull = 1, bite = 0, t = nil, long = 0.2, from = 0, up = false, changed = nil }
end

-- ratio: speed as a part of top speed. gas: 0 to 1. spinning: the driven wheels lost their grip.
-- Returns true in the moment it changes up. box.changed is "up" or "down" in the step in which it changes.
function Gears.step(box: Box, ratio: number, gas: number, spinning: boolean, dt: number): boolean
	local k = box.kind
	local ends = k.ends
	box.changed = nil
	box.wait -= dt
	if box.wait <= 0 then
		if box.gear < #ends and ratio > ends[box.gear] then
			box.gear += 1
			box.wait = 0.7 + k.time
			box.t, box.long, box.from, box.up, box.changed = 0, k.time, box.rpm, true, "up"
		elseif box.gear > 1 and ratio < ends[box.gear - 1] * 0.78 then
			box.gear -= 1
			box.wait = 0.42
			box.t, box.long, box.from, box.up, box.changed = 0, math.max(k.time * 0.7, 0.16), box.rpm, false, "down"
		end
	end
	local want = math.clamp(ratio / ends[box.gear], 0, 1)
	if box.gear == 1 then
		want = math.max(want, 0.26 * gas) -- pulling away, the clutch still slips
	end
	-- wheelspin lets the engine run up, but it swells and fades. It must never flicker
	box.spin += ((spinning and 1 or 0) - box.spin) * math.min(1, dt * 3)
	want += (0.92 - want) * box.spin * 0.7
	box.bite = math.max(0, box.bite - dt / 0.22)
	local t = box.t
	if t then
		t += dt
		local x = math.min(t / box.long, 1)
		box.rpm = box.from + (want - box.from) * (x * x * (3 - 2 * x))
		if box.up then
			box.pull = 1 - k.dip * math.min(1, x / 0.14, (1 - x) / 0.2)
		else
			box.pull = math.max(k.blip, 1 - x)
		end
		if x >= 1 then
			box.t, box.pull = nil, 1
			box.bite = box.up and gas or 0
		else
			box.t = t
		end
	else
		-- in gear the engine is tied to the wheels
		box.pull = 1
		box.rpm += (want - box.rpm) * math.min(1, dt * (box.gear == 1 and want < 0.3 and 5 or 13))
	end
	return box.changed == "up"
end

return Gears
