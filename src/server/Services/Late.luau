--[[
	Late: the delay of a connection.
	The server sees what a player's device moves as it was a moment ago, and what it says to a car over there gets there
	another moment later. So everybody who plans something for a moving car works with where it will be by then.
]]
local Players = game:GetService("Players")

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local MOST = 0.35 -- seconds. With more delay than that nobody can plan any more
local Late = {}

local known: { [Player]: number } = {}

-- seconds from the server to this player's device and back
function Late.of(player: Player?): number
	return player and known[player] or 0
end

-- Where a body will be in `t` seconds if it goes on along the bend it is in, and which way it will look. Both flat ways
function Late.pose(root: BasePart, t: number): (Vector3, Vector3)
	local pos, look, v = root.Position, root.CFrame.LookVector, root.AssemblyLinearVelocity
	look = V3(look.X, 0, look.Z)
	look = look.Magnitude > 0.05 and look.Unit or V3(0, 0, -1)
	if t <= 0.01 then
		return pos, look
	end
	local turn = math.clamp(root.AssemblyAngularVelocity.Y * t, -0.7, 0.7)
	local way = CFrame.fromAxisAngle(UP, turn / 2):VectorToWorldSpace(V3(v.X, 0, v.Z)) * t
	return pos + way + V3(0, v.Y * t, 0), CFrame.fromAxisAngle(UP, turn):VectorToWorldSpace(look)
end

Players.PlayerRemoving:Connect(function(player)
	known[player] = nil
end)
task.spawn(function()
	while true do
		for _, p in Players:GetPlayers() do
			local now = math.min(p:GetNetworkPing(), MOST)
			local was = known[p] or now
			known[p] = was + (now - was) * 0.4
		end
		task.wait(0.4)
	end
end)

return Late
