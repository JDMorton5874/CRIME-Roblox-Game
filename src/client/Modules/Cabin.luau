--[[
	Cabin: the small sounds of the car you sit in. The door, the starter, the hand on the gear lever, and a truck that
	lets off its air brakes when it comes to rest.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motors = require(ReplicatedStorage.Shared.Motors)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local Cabin = {}
local starter = { four = "startFour", sport4 = "startFour", six = "startSix", rally6 = "startSix", flat6 = "startSix", cruiser8 = "startV8", muscle8 = "startV8", blown8 = "startV8", italian8 = "startExotic", twelve = "startExotic", diesel = "startTruck" }
local near = { min = 40, range = 120 }

local function door(root: BasePart, engine: string)
	local truck = engine == "diesel"
	Audio.take("door", root.Position, truck and 0.42 or 0.32, truck and 0.82 or 1, near)
end

function Cabin.start()
	local last: Model? = nil
	local fast = false
	State.on("driving", function(model: Model?)
		local root = model and model.PrimaryPart
		if not model or not root then
			last, fast = nil, false
			return
		end
		if model == last then
			return
		end
		last = model
		local m = Motors.of(model)
		if root.AssemblyLinearVelocity.Magnitude > 12 then
			return -- already on its way
		end
		door(root, m.engine)
		local s = starter[m.engine]
		if s then
			Audio.take(s, root.Position, 0.34 * m.loud, m.tune, near, 0, 0.12)
		end
	end)
	State.on("riding", function(model: Model?)
		if model and model.PrimaryPart then
			door(model.PrimaryPart, Motors.of(model).engine)
		end
	end)
	State.on("gear", function(way: string, gas: number)
		local model = State.driving
		local root = model and model.PrimaryPart
		if not model or not root then
			return
		end
		local m = Motors.of(model)
		if m.box == "stick" and Drive.mph > 6 then
			Audio.take("stick", root.Position, way == "up" and 0.26 or 0.16, 0.95 + math.random() * 0.12, near)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			local model = State.driving
			if model and model.PrimaryPart and Motors.of(model).box == "truck" then
				if Drive.mph > 22 then
					fast = true
				elseif fast and Drive.mph < 1.5 then
					fast = false
					Audio.take("air", model.PrimaryPart.Position, 0.3, 0.95 + math.random() * 0.1, near)
				end
			end
		end
	end)
end

return Cabin
