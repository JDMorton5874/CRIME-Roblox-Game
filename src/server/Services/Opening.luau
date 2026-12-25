--[[
	Opening: the first minute of every new driver. You are already moving, the cops are already behind you, and there is a
	ramp across the highway. It cannot be lost: whoever misses the ramp still gets away in the end.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Jumps = require(Shared.StuntJumps)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Heat = require(script.Parent.Heat)
local Npc = require(script.Parent.Npc)
local Stunts = require(script.Parent.Stunts)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Opening = {}
local FROM = V3(-1004, 0, -1161) -- Route 18, before the long bend down to the beach
local RAMP = "getaway"
local PAY = 2500
local LONG = 48 -- seconds until the cops give up by themselves
local running: { [Player]: any } = {}

-- the right lane of the highway, looking down to the beach
function Opening.place(): CFrame
	local e, k = Roads.nearest(FROM, 400)
	local pts = Roads.edges[e].pts
	local a, b = pts[k], pts[k + 1] or pts[k - 1]
	local d = (b - a) * V3(1, 0, 1)
	d = d.Z + d.X * -0.4 < 0 and -d.Unit or d.Unit
	-- somebody else may have picked their car a second ago: then this one starts a lane over or further back
	local at
	for try = 0, 11 do
		local p = a + d:Cross(V3(0, 1, 0)) * (try % 2 == 0 and 20 or 7) - d * (try // 2 * 30)
		at = CFrame.lookAt(V3(p.X, a.Y + 0.2, p.Z), V3(p.X, a.Y + 0.2, p.Z) + d)
		if not Vehicles.near(at.Position, 13) and not Vehicles.taken(at.Position, 13) then
			break
		end
	end
	Vehicles.promise(at.Position, 8)
	return at
end

local function finish(player: Player, landed: boolean)
	local r = running[player]
	if not r then
		return
	end
	running[player] = nil
	player:SetAttribute("Opening", nil)
	Heat.clear(player)
	local data = Data.get(player)
	if data and data.tut == 0 then
		data.tut = 1
		Data.touch(player, "tut")
		Economy.give(player, PAY, "Clean getaway")
	end
	Net.send(player, "OpeningDone", landed)
end

function Opening.running(player: Player): boolean
	return running[player] ~= nil
end

-- said before the first car is there, so nobody starts the first job in the meantime
function Opening.expect(player: Player)
	running[player] = { at = os.clock() }
end
function Opening.cancel(player: Player)
	running[player] = nil
end

-- the car already stands at Opening.place() with the player in it
function Opening.begin(player: Player)
	running[player] = { at = os.clock() }
	player:SetAttribute("Opening", true)
	Net.send(player, "Opening", RAMP)
	task.delay(0.7, function()
		if running[player] then
			Heat.atLeast(player, 2)
			Npc.tail(player, 2)
		end
	end)
end

function Opening.start()
	Stunts.onLand(function(player)
		if running[player] then
			task.wait(1.1)
			finish(player, true)
		end
	end)
	Net.on("OpeningLand", {}, 1, function(player)
		local r = running[player]
		local pos = Vehicles.position(player)
		if r and pos and os.clock() - r.at > 5 and (pos - Jumps[RAMP].lip.Position).Magnitude < 460 then
			task.wait(1)
			finish(player, true)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		running[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, r in running do
				local t = os.clock() - r.at
				local pos = Vehicles.position(player)
				if t > LONG or t > 6 and not Vehicles.of(player) or pos and pos.Z > 120 then -- past the pier without the ramp
					finish(player, false)
				end
			end
		end
	end)
end

return Opening
