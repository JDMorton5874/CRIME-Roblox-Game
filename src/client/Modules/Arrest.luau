--[[
	Arrest: the moment they have you. The car is held where it stands, the picture moves in low past the patrol car behind
	you, and then it is over. Nobody jumps out of a car that has no player in it.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Util = require(ReplicatedStorage.Shared.Util)
local Audio = require(script.Parent.Audio)
local Cut = require(script.Parent.Cut)
local State = require(script.Parent.State)

local V3 = Vector3.new
local Arrest = {}
local LONG = 2.7 -- seconds, the server waits as long (Heat)

-- the patrol car that is closest, to look past it
local function closest(pos: Vector3): Vector3?
	local best, bd = nil, 70
	for _, m in workspace.Npc:GetChildren() do
		if m:GetAttribute("Role") == "cop" and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d < bd then
				best, bd = m.PrimaryPart.Position, d
			end
		end
	end
	return best
end

local function scene()
	local car = State.inside()
	local root = car and car.PrimaryPart
	if not root then
		return
	end
	Audio.muffle(true)
	local cop = closest(root.Position)
	local from = cop and Util.flat(cop - root.Position) or -Util.flat(root.CFrame.LookVector)
	from = from.Magnitude > 1 and from.Unit or V3(0, 0, 1)
	local side = from:Cross(V3(0, 1, 0))
	task.delay(LONG, Audio.muffle, false)
	Cut.play(LONG, function(t)
		t = TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local mid = root.Position + V3(0, 1.6, 0)
		-- from the other side of your car, so it stands in front and the lights of the cops are behind it
		local want = mid - from * Util.lerp(21, 15, t) + side * Util.lerp(13, 8, t) + V3(0, Util.lerp(6.5, 2.6, t), 0)
		return CFrame.lookAt(Cut.room(mid, want), mid + from * 6), Util.lerp(62, 50, t)
	end)
end

function Arrest.start()
	Net.on("Busted", scene)
end

return Arrest
