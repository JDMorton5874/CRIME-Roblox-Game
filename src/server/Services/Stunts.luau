--[[
	Stunts: checks the stunt jumps and pays for them. The flight itself happens on the driver's device, so the server
	only believes a jump that left the ramp and came down far enough behind it, in the same car, on its wheels.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Jumps = require(Shared.StuntJumps)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)
local Dailies = require(script.Parent.Dailies)
local Mastery = require(script.Parent.Mastery)
local Economy = require(script.Parent.Economy)
local Vehicles = require(script.Parent.Vehicles)

local Stunts = {}
local flying: { [Player]: any } = {}
local hooks = {}
-- fn(player, id) runs after every good landing
function Stunts.onLand(fn)
	table.insert(hooks, fn)
end

local function where(player: Player, id: string): (any, Model?, Vector3?)
	local j = Jumps[id]
	local model = Vehicles.of(player)
	local root = model and model.PrimaryPart
	if type(j) ~= "table" or not j.lip or not root then
		return nil
	end
	return j, model, j.lip:PointToObjectSpace(root.Position)
end

local function takeoff(player: Player, id: string)
	local j, model, at = where(player, id)
	-- the car may be a bit further along by the time the message is here
	if not j or math.abs(at.X) > 34 or at.Z > 40 or at.Z < -120 then
		return
	end
	flying[player] = { id = id, at = os.clock(), model = model }
	Vehicles.spare(model, 6)
end

local function landed(player: Player, id: string)
	local f = flying[player]
	flying[player] = nil
	local j, model, at = where(player, id)
	local data = Data.get(player)
	if not f or not j or not data or f.id ~= id or f.model ~= model or os.clock() - f.at < 0.6 or os.clock() - f.at > 14 then
		return
	end
	local far = -at.Z
	if far < (j.hidden and 30 or Jumps.least) or far > 420 or math.abs(at.X) > far * 0.7 + 30 or model.PrimaryPart.CFrame.UpVector.Y < 0.4 then
		return
	end
	if j.hidden then
		for _, fn in hooks do
			task.spawn(fn, player, id)
		end
		return
	end
	local first = not data.jumps[id]
	data.jumps[id] = math.max(data.jumps[id] or 0, math.floor(far))
	Data.touch(player, "jumps")
	local n = Jumps.count(data.jumps)
	local all = first and n == #Jumps.list
	if first then
		Economy.give(player, Jumps.pay, "Stunt jump")
		Economy.xp(player, player:GetAttribute("Team") or "Street", 120)
	end
	if all then
		Economy.give(player, Jumps.allPay, "Every stunt jump")
		if not data.finishes[Jumps.allPaint] then
			data.finishes[Jumps.allPaint] = true
			Data.touch(player, "finishes")
		end
		Net.all("News", player.DisplayName .. " landed every stunt jump in the county", player.UserId)
	end
	Net.send(player, "Stunt", { id = id, far = math.floor(far), first = first, n = n, all = all })
	Dailies.add(player, "jump")
	Mastery.add(player, Mastery.points.jump)
	for _, fn in hooks do
		task.spawn(fn, player, id)
	end
end

function Stunts.start()
	Net.on("Takeoff", { "string" }, 2, takeoff)
	Net.on("Landed", { "string" }, 2, landed)
	Players.PlayerRemoving:Connect(function(player)
		flying[player] = nil
	end)
end

return Stunts
