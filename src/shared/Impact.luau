--[[
	Impact: what a hit does, by how hard it was and by what was hit. One place for the numbers, so the dent you see, the
	damage you get and the speed you lose always tell the same story.
	"hard" is how much speed the hit took, in studs per second (1 mph = 1.2). The energy counts, not the speed: twice as
	fast does four times as much damage. A tap leaves a scratch, 30 mph a dent, and from 90 mph on the front is gone.
]]
local Impact = {}

Impact.CAR, Impact.POLE, Impact.WALL = 1, 2, 3

local harm = { 0.85, 1.2, 1 } -- a car gives way and takes half of it. A pole puts everything into one spot
local fold = { 0.9, 1.15, 1 }

-- Points of the 100 a car has. side: "front" with the engine behind it, "side" or "back"
function Impact.damage(hard: number, kind: number?, side: string?): number
	if hard < 14 then
		return 0
	end
	local where = side == "back" and 0.65 or side == "side" and 0.9 or 1
	return hard * hard * 0.0023 * (harm[kind or 3] or 1) * where
end

-- How deep the metal goes in, in studs
function Impact.depth(hard: number, kind: number?): number
	return math.min(1.3, 1.25 * math.clamp((hard - 12) / 92, 0, 1.1) ^ 1.45 * (fold[kind or 3] or 1))
end

-- Something breaks off when it is hit. need: the speed that takes, share: its part of the weight of both together.
-- Returns the speed the car has left
function Impact.through(speed: number, need: number, share: number): number
	return math.sqrt(math.max(speed * speed - need * need, 0)) * (1 - share)
end

-- Does the driver go through the windshield? Only head first into something that does not give way, at more than 100 mph.
-- ahead: how much of the hit came from straight in front, 1 is all of it
function Impact.flies(hard: number, kind: number?, ahead: number): boolean
	return hard >= 128 and (kind == Impact.POLE or kind == Impact.WALL) and ahead > 0.8
end

-- The speed a car bounces back with. Nearly all of the energy goes into bending metal
function Impact.back(hard: number): number
	return math.clamp(hard * 0.07, 2, 11)
end

-- What kind of thing is this to a car that runs into it?
function Impact.kindOf(p: Instance?): number
	if not p or not p:IsA("BasePart") then
		return Impact.WALL
	end
	local name = p.Name
	if p.Parent and p.Parent.Name == "Trunks" or name:find("Tree") or name:find("Pole") or name:find("Post") or name:find("Lamp") or name == "Palm" then
		return Impact.POLE
	end
	-- anything narrow and tall is a pole
	local size = (p :: BasePart).Size
	return size.Y > 4 and math.max(size.X, size.Z) < 4.5 and Impact.POLE or Impact.WALL
end

-- "x,y,z,dx,dy,dz,depth,kind": which side of the car is that?
function Impact.side(dz: number): string
	return dz > 0.6 and "front" or dz < -0.6 and "back" or "side"
end

return Impact
