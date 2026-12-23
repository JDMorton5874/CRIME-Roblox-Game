-- TestServer: helpers for playtests only. Copied into ServerScriptService by hand while testing.
local S = game:GetService("ServerScriptService").Services
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Vehicles, Heat, Economy, Data, Garages, Npc, HotList, Extras, Calls, Crews = require(S.Vehicles), require(S.Heat), require(S.Economy), require(S.Data), require(S.Garages), require(S.Npc), require(S.HotList), require(S.Extras), require(S.Calls), require(S.Crews)
local Teams = require(RS.Shared.Teams)

local cmd = {}
function cmd.tp(p, x, y, z, yaw)
	local m = Vehicles.of(p)
	local cf = CFrame.new(tonumber(x), tonumber(y), tonumber(z)) * CFrame.Angles(0, math.rad(tonumber(yaw or 0)), 0)
	if m then
		pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
		Vehicles.place(m, cf)
		return "car moved"
	end
	Heat.move(p, cf)
	return "moved"
end
function cmd.cash(p, n) return tostring(Economy.give(p, tonumber(n), "Test")) end
function cmd.level(p, team, n)
	local need = 0
	for i = 1, tonumber(n) - 1 do need += Teams.need(i) end
	Data.get(p).xp[team] = need
	Data.touch(p, "xp")
	p:SetAttribute("Level", tonumber(n))
	Crews.equip(p)
	return "level set"
end
function cmd.heat(p, n) Heat.clear(p) if tonumber(n) > 0 then Heat.add(p, tonumber(n)) end return "heat " .. Heat.get(p) end
function cmd.clock(_, t)
	workspace:SetAttribute("FreezeClock", t ~= "run" or nil)
	if t ~= "run" then game:GetService("Lighting").ClockTime = tonumber(t) end
	return "clock " .. t
end
function cmd.tut(p, n) Data.get(p).tut = tonumber(n) Data.touch(p, "tut") return "tut" end
function cmd.boosted(p, n) Data.get(p).stats.boosted = tonumber(n) return "boosted" end
function cmd.hot()
	local t = {}
	for _, m in Vehicles.folder:GetChildren() do
		if m:GetAttribute("Kind") == "hot" and m.PrimaryPart then
			local q = m.PrimaryPart.Position
			table.insert(t, string.format("%s tier %s at %d,%d,%d only=%s by=%s", m:GetAttribute("CarId"), tostring(m:GetAttribute("Tier")), q.X, q.Y, q.Z, tostring(m:GetAttribute("Only")), tostring(m:GetAttribute("BoostedBy"))))
		end
	end
	return table.concat(t, "\n")
end
function cmd.save(p)
	local d = Data.get(p)
	return game:GetService("HttpService"):JSONEncode(d)
end
function cmd.npcs()
	local t = {}
	for _, u in Npc.units do
		local q = u.root.Position
		table.insert(t, string.format("%s %s %d,%d,%d v=%d hp=%d", u.kind, u.model:GetAttribute("CarId"), q.X, q.Y, q.Z, u.root.AssemblyLinearVelocity.Magnitude / 1.2, u.hp))
	end
	return table.concat(t, "\n")
end
function cmd.kill(p) p.Character:FindFirstChildOfClass("Humanoid").Health = 0 return "ok" end
function cmd.hurt(p, n) local m = Vehicles.of(p) Vehicles.hurt(m, tonumber(n)) return tostring(m:GetAttribute("Hp")) end
function cmd.gun(p, id) Data.get(p).guns[id] = true Data.touch(p, "guns") Crews.equip(p) return "gun" end

local f = Instance.new("BindableFunction")
f.Name = "TestCtl"
f.Parent = game:GetService("ServerStorage")
f.OnInvoke = function(line)
	local parts = line:split(" ")
	local p = Players:GetPlayers()[1]
	local fn = cmd[parts[1]]
	if not fn then return "no such command" end
	return fn(p, table.unpack(parts, 2))
end
print("TEST server ready")
