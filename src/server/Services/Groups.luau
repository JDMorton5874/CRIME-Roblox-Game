--[[
	Groups: what bumps into what, for the two groups that are not in the saved place.
		Body    limbs of somebody who went down. They touch the ground, walls and cars, but not people or small things
		Loose   parts off a car, glass, knocked over signs and lamp posts. They touch only the world, so that nobody's car
		        jumps over a mirror on the road
]]
local PhysicsService = game:GetService("PhysicsService")

local Groups = {}

local apart = {
	Body = { "People", "Npc", "NoCars" },
	Loose = { "People", "Npc", "NoCars", "Cars", "Body", "Loose" },
}

function Groups.start()
	for name in apart do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	for name, others in apart do
		for _, other in others do
			PhysicsService:CollisionGroupSetCollidable(name, other, false)
		end
	end
end

return Groups
