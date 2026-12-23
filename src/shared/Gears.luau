--[[
	Gears: an automatic gearbox for the dial and the sound. Five long gears. It never hunts between two of them, it takes
	its time between two changes, and the revs glide instead of jumping. Used for your own car and for everybody else's.
]]
local Gears = {}

-- where each gear hands over to the next, as a part of the car's top speed
local ENDS = { 0.27, 0.45, 0.635, 0.82, 1.03 }

export type Box = { gear: number, rpm: number, wait: number, spin: number }

function Gears.new(): Box
	return { gear = 1, rpm = 0, wait = 0, spin = 0 }
end

-- ratio: speed as a part of top speed. gas: 0 to 1. spinning: the driven wheels lost their grip.
-- Returns true in the moment it changes up.
function Gears.step(box: Box, ratio: number, gas: number, spinning: boolean, dt: number): boolean
	local up = false
	box.wait -= dt
	if box.wait <= 0 then
		if box.gear < #ENDS and ratio > ENDS[box.gear] then
			box.gear += 1
			box.wait = 0.9
			up = true
		elseif box.gear > 1 and ratio < ENDS[box.gear - 1] * 0.8 then
			box.gear -= 1
			box.wait = 0.45
		end
	end
	local want = math.clamp(ratio / ENDS[box.gear], 0, 1)
	if box.gear == 1 then
		want = math.max(want, 0.22 * gas) -- pulling away
	end
	-- wheelspin lets the engine run up, but it swells and fades. It must never flicker
	box.spin += ((spinning and 1 or 0) - box.spin) * math.min(1, dt * 2.5)
	want += (0.9 - want) * box.spin * 0.7
	box.rpm += (want - box.rpm) * math.min(1, dt * (want > box.rpm and 7 or 4.5))
	return up
end

return Gears
