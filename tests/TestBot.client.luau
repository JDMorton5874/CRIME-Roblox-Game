-- TestBot: drives the real game through the real controls. Injected during a playtest only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local me = Players.LocalPlayer
local M = me.PlayerScripts:WaitForChild("Client"):WaitForChild("Modules")
local Drive, Gps, State = require(M.Drive), require(M.Gps), require(M.State)
local Net = require(RS.Shared.Net)
local Util = require(RS.Shared.Util)

local bot = { on = false, max = 999, stuck = 0, crashes = 0, top = 0 }
State.on("crash", function() bot.crashes += 1 end)

local function ahead(pos, dist)
	local pts = Gps.route
	if #pts < 2 then return nil end
	local at, bd = 1, math.huge
	for i = 1, #pts do
		local d = Util.dist2(pts[i], pos)
		if d < bd then at, bd = i, d end
	end
	local left, last = dist, pos
	for i = at + 1, #pts do
		local d = Util.dist2(pts[i], last)
		if d >= left then return last:Lerp(pts[i], left / d) end
		left -= d
		last = pts[i]
	end
	return pts[#pts]
end

local slowT, back = 0, 0
RunService.PreSimulation:Connect(function(dt)
	if not bot.on then return end
	local t = Drive.touch
	local car = State.driving
	if not car or not car.PrimaryPart then return end
	local root = car.PrimaryPart
	local pos = root.Position
	local speed = Util.flat(root.AssemblyLinearVelocity).Magnitude
	bot.top = math.max(bot.top, speed / 1.2)
	local g = Gps.current()
	if not g or not g.pos then
		for k in t do t[k] = false end
		return
	end
	local goalDist = Util.dist2(g.pos, pos)
	local p1 = ahead(pos, 16 + speed * 0.32)
	local p2 = ahead(pos, 40 + speed * 0.95)
	if not p1 then return end
	local dir = Util.flat(p2 - p1)
	if dir.Magnitude > 4 and not g.race then
		p1 += dir.Unit:Cross(Vector3.new(0, 1, 0)) * 7
	end
	if goalDist < 40 then p1 = g.pos end
	local rel = root.CFrame:PointToObjectSpace(Vector3.new(p1.X, pos.Y, p1.Z))
	local ang = math.atan2(rel.X, -rel.Z)
	t.left, t.right = ang < -0.05, ang > 0.05
	local bend = 0
	local prev = nil
	for k = 0, 4 do
		local u, w = ahead(pos, 6 + k * (6 + speed * 0.28)), ahead(pos, 14 + (k + 1) * (6 + speed * 0.28))
		local d = u and w and Util.flat(w - u)
		if d and d.Magnitude > 2 then
			if prev then bend = math.max(bend, math.acos(math.clamp(prev:Dot(d.Unit), -1, 1))) end
			prev = prev or d.Unit
		end
	end
	local want = math.min(bot.max, 300 / (1 + bend * 3.4))
	if not g.race then want = math.min(want, goalDist * 0.9 + (goalDist < 24 and -20 or 4)) end
	if back > 0 then
		back -= dt
		t.gas, t.brake = false, true
		t.left, t.right = t.right, t.left
		return
	end
	t.gas = speed < want
	t.brake = speed > want + 14
	t.hand = false
	t.nitro = bot.nitro == true and bend < 0.12 and speed > 40
	if speed < 4 and want > 8 and not Drive.frozen then
		slowT += dt
		if slowT > 1.6 then
			slowT, back = 0, 1.3
			bot.stuck += 1
		end
	else
		slowT = 0
	end
end)

local function stop()
	bot.on = false
	for k in Drive.touch do Drive.touch[k] = false end
	Drive.touch.brake = true
	task.wait(1.4)
	Drive.touch.brake = false
end
local function status()
	local car = State.driving
	local pos = State.position()
	local g = Gps.current()
	return string.format("cash=%d tut=%s heat=%d seen=%s hide=%s car=%s mph=%d hp=%s pos=%s goal=%s dist=%s left=%d crashes=%d stuck=%d top=%d", State.data.cash or -1, tostring(State.data.tut), State.heat(), tostring(me:GetAttribute("Seen")), tostring(me:GetAttribute("Hiding")),
		car and car:GetAttribute("CarId") or "none", Drive.mph, tostring(car and car:GetAttribute("Hp")), pos and string.format("%d,%d,%d", pos.X, pos.Y, pos.Z) or "?", g and g.title or "none",
		g and g.pos and pos and tostring(math.floor((g.pos - pos).Magnitude)) or "-", Gps.left, bot.crashes, bot.stuck, bot.top)
end

local ctl = Instance.new("BindableFunction")
ctl.Name = "BotCtl"
ctl.Parent = RS
ctl.OnInvoke = function(code)
	if code == "status" then return status() end
	if code == "go" then bot.on = true bot.crashes, bot.stuck, bot.top = 0, 0, 0 return "going" end
	if code == "stop" then stop() return status() end
	if code == "nitro" then bot.nitro = not bot.nitro return tostring(bot.nitro) end
	if code == "boost" then
		for _, m in workspace.Vehicles:GetChildren() do
			local r = m.PrimaryPart
			if m:GetAttribute("Kind") == "hot" and r and (r.Position - State.position()).Magnitude < 26 then
				local id = m:GetAttribute("HotId")
				local ok, info = Net.ask("BoostStart", id)
				if not ok then return "start: " .. tostring(info) end
				task.wait(1.6)
				return "boost tier " .. tostring(info) .. " done=" .. tostring(Net.ask("BoostDone", id))
			end
		end
		return "no hot car close"
	end
	if code:sub(1, 4) == "ask " then
		local parts = code:split(" ")
		local args = {}
		for i = 3, #parts do args[#args + 1] = tonumber(parts[i]) or parts[i] end
		local a, b = Net.ask(parts[2], table.unpack(args))
		return tostring(a) .. " " .. tostring(b)
	end
	if code:sub(1, 5) == "send " then
		local parts = code:split(" ")
		local args = {}
		for i = 3, #parts do
			local v = parts[i]
			if v == "true" then args[#args + 1] = true elseif v == "false" then args[#args + 1] = false else args[#args + 1] = tonumber(v) or v end
		end
		Net.send(parts[2], table.unpack(args))
		return "sent"
	end
	if code:sub(1, 5) == "mark " then
		local x, y, z = code:match("mark (%S+) (%S+) (%S+)")
		State.set("waypoint", Vector3.new(tonumber(x), tonumber(y), tonumber(z)))
		return "marked"
	end
	if code:sub(1, 5) == "open " then
		require(M.Hud).open[code:sub(6)]()
		return "opened"
	end
	if code == "close" then require(M.Ui).close() return "closed" end
	return "?"
end
print("BOT ready")
