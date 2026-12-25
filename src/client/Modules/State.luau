--[[
	State: what this device knows about the player and the county. Other modules listen for changes.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)

local State = {}
local me = Players.LocalPlayer
State.data = {} :: any -- the save, as sent by the server
State.ready = false
State.hot = {}
State.calls = {}
State.job = nil :: any -- current delivery, tow, courier or medical job
State.waypoint = nil :: Vector3?
State.driving = nil :: Model? -- the car this player is driving
State.riding = nil :: Model? -- the car this player only rides along in

local listeners: { [string]: { (any) -> () } } = {}

-- keys are save fields, or: hot, calls, job, waypoint, driving, riding, ready
function State.on(key: string, fn: (any) -> ())
	listeners[key] = listeners[key] or {}
	table.insert(listeners[key], fn)
end
function State.fire(key: string, value: any?)
	for _, fn in listeners[key] or {} do
		task.spawn(fn, value)
	end
end

function State.set(key: string, value: any)
	(State :: any)[key] = value
	State.fire(key, value)
end

function State.team(): string
	return me:GetAttribute("Team") or "Street"
end
function State.heat(): number
	return me:GetAttribute("Heat") or 0
end
function State.setting(key: string, default: any): any
	local s = State.data.settings
	if s and s[key] ~= nil then
		return s[key]
	end
	return default
end

-- the car this player sits in, at the wheel or next to it
function State.inside(): Model?
	return State.driving or State.riding
end

function State.position(): Vector3?
	local car = State.driving
	if car and car.PrimaryPart then
		return car.PrimaryPart.Position
	end
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position or nil
end

function State.start()
	Net.on("State", function(patch)
		for k, v in patch do
			State.data[k] = v
		end
		if not State.ready and State.data.cars then
			State.ready = true
			State.fire("ready")
		end
		for k, v in patch do
			State.fire(k, v)
		end
	end)
	Net.on("Hot", function(list)
		State.set("hot", list)
	end)
	Net.on("Calls", function(list)
		State.set("calls", list)
	end)
	Net.on("Job", function(job)
		job.ends = job.time and os.clock() + job.time or nil
		State.set("job", job)
	end)
	local function over()
		State.set("job", nil)
	end
	Net.on("JobOver", over)
	Net.on("Delivered", over)
	Net.on("CallDone", over)
	Net.on("MissionPassed", over)
	me:GetAttributeChangedSignal("Team"):Connect(function()
		State.set("job", nil)
		State.set("calls", {})
		State.fire("team", State.team())
	end)
end

return State
