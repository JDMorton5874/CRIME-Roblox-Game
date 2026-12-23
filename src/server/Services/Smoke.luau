--[[
	Smoke: clouds that nobody can see through. Kept apart so the cops and the kits can both ask about it.
]]
local Smoke = {}
local clouds = {}
Smoke.radius = 26

function Smoke.add(pos: Vector3, life: number)
	table.insert(clouds, { pos = pos, ends = os.clock() + life })
end

function Smoke.covers(pos: Vector3): boolean
	local now = os.clock()
	for i = #clouds, 1, -1 do
		local c = clouds[i]
		if now > c.ends then
			table.remove(clouds, i)
		elseif (c.pos - pos).Magnitude < Smoke.radius then
			return true
		end
	end
	return false
end

return Smoke
