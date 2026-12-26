-- TestBot: drives the real game through the real controls. Injected during a playtest only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local me = Players.LocalPlayer
local M = me.PlayerScripts:WaitForChild("Client"):WaitForChild("Modules")
local Drive, Gps, State = require(M.Drive), require(M.Gps), require(M.State)
local Net = require(RS.Shared.Net)
local Util = require(RS.Shared.Util)
local groundOnly = RaycastParams.new()
groundOnly.FilterType = Enum.RaycastFilterType.Include
groundOnly.FilterDescendantsInstances = { workspace:WaitForChild("Map"), workspace.Terrain }
local bot = { on = false, max = 999, stuck = 0, crashes = 0, top = 0 }
State.on("crash", function() bot.crashes += 1 end)
local function ahead(pos, dist)
	local pts = Gps.route
	if #pts < 2 then return nil end
	local at, bd = 1, math.huge
	for i = 1, #pts do local d = Util.dist2(pts[i], pos) if d < bd then at, bd = i, d end end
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
-- cruise <mph> x z x z ...: round and round along the roads, like somebody who knows how to drive
local function lap(pos)
	local raw, from = {}, pos
	for i = 1, #bot.tour + 1 do
		local to = bot.tour[(bot.leg + i - 2) % #bot.tour + 1]
		local r = require(RS.Shared.Roads).route(from, to)
		for k = 1, #r - (i <= #bot.tour and 1 or 0) do
			if #raw == 0 or Util.dist2(raw[#raw], r[k]) > 5 then table.insert(raw, r[k]) end
		end
		from = to
	end
	bot.path = require(RS.Shared.Path).make(raw, { side = 7, round = 28, grip = 92, brakes = 48 })
end
RunService.PreSimulation:Connect(function(dt)
	local car = State.driving
	if not bot.tour or not car or not car.PrimaryPart then return end
	local Path, t = require(RS.Shared.Path), Drive.touch
	local root = car.PrimaryPart
	local pos, vel = root.Position, Util.flat(root.AssemblyLinearVelocity)
	local speed = vel.Magnitude
	if not bot.path or Path.left(bot.path) < 150 or bot.path.off > 60 then
		-- on to the point of the tour that comes next
		local best, bd = 1, math.huge
		for i, q in bot.tour do local d = Util.dist2(q, pos) if d < bd then best, bd = i, d end end
		bot.leg = best % #bot.tour + 1
		lap(pos)
	end
	local to, allowed = Path.follow(bot.path, pos, speed, 9 + speed * 0.3)
	-- somebody slow in the lane: past him on the left
	local look = Util.flat(root.CFrame.LookVector).Unit
	for _, f in { workspace.Npc, workspace.Loose } do
		for _, m in f:GetChildren() do
			local r = m:IsA("Model") and m.PrimaryPart
			local rel = r and Util.flat(r.Position - pos)
			local far = rel and rel:Dot(look)
			if far and far > 6 and far < 20 + speed * 0.8 and (rel - look * far).Magnitude < 8 and r.AssemblyLinearVelocity:Dot(look) < speed - 8 then
				to -= look:Cross(Vector3.new(0, 1, 0)) * 11
				break
			end
		end
	end
	local rel = root.CFrame:PointToObjectSpace(Vector3.new(to.X, pos.Y, to.Z))
	local ang = math.atan2(rel.X, -rel.Z)
	local press = os.clock() % 0.13 / 0.13 < math.clamp(math.abs(ang) * 3.4, 0, 1) and math.abs(ang) > 0.015
	t.left, t.right = press and ang < 0, press and ang > 0
	bot.top = math.max(bot.top, speed / 1.2)
	if back > 0 then
		back -= dt
		t.gas, t.brake = false, true
		t.left, t.right = t.right, t.left
		return
	end
	local want = math.min(allowed, bot.cruise)
	t.gas, t.brake, t.hand = speed < want, speed > want + 10, false
	slowT = speed < 4 and not Drive.frozen and slowT + dt or 0
	if slowT > 1.2 then slowT, back = 0, 1.2 bot.stuck += 1 end
end)
RunService.PreSimulation:Connect(function(dt)
	if not bot.on or bot.tour then return end
	local t = Drive.touch
	local car = State.driving
	if not car or not car.PrimaryPart then return end
	local root = car.PrimaryPart
	local pos = root.Position
	local speed = Util.flat(root.AssemblyLinearVelocity).Magnitude
	bot.top = math.max(bot.top, speed / 1.2)
	local g = Gps.current()
	if not g or not g.pos then for k in t do t[k] = false end return end
	local goalDist = Util.dist2(g.pos, pos)
	local p1 = ahead(pos, 16 + speed * 0.32)
	local p2 = ahead(pos, 40 + speed * 0.95)
	if not p1 then return end
	local dir = Util.flat(p2 - p1)
	if dir.Magnitude > 4 and not g.race then p1 += dir.Unit:Cross(Vector3.new(0, 1, 0)) * 7 end
	if goalDist < 40 then p1 = g.pos end
	local rel = root.CFrame:PointToObjectSpace(Vector3.new(p1.X, pos.Y, p1.Z))
	local ang = math.atan2(rel.X, -rel.Z)
	-- taps like a person on a keyboard: a small correction is a short tap
	local press = os.clock() % 0.13 / 0.13 < math.clamp(math.abs(ang) * 3.2, 0, 1) and math.abs(ang) > 0.02
	t.left, t.right = press and ang < 0, press and ang > 0
	bot.draft = math.max(bot.draft or 0, Drive.draft)
	local bend, prev = 0, nil
	for k = 0, 4 do
		local u, w = ahead(pos, 6 + k * (6 + speed * 0.28)), ahead(pos, 14 + (k + 1) * (6 + speed * 0.28))
		local d = u and w and Util.flat(w - u)
		if d and d.Magnitude > 2 then
			if prev then bend = math.max(bend, math.acos(math.clamp(prev:Dot(d.Unit), -1, 1))) end
			prev = prev or d.Unit
		end
	end
	local want = math.min(bot.max, 300 / (1 + bend * 3.4))
	if not g.race and not bot.ram then want = math.min(want, goalDist * 0.9 + (goalDist < 24 and -20 or 4)) end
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
		if slowT > 1.6 then slowT, back = 0, 1.3 bot.stuck += 1 end
	else slowT = 0 end
end)
local function stop()
	bot.on, bot.tour, bot.path = false, nil, nil
	for k in Drive.touch do Drive.touch[k] = false end
	Drive.touch.brake = true
	task.wait(1.4)
	Drive.touch.brake = false
end
local function status()
	local car = State.driving
	local pos = State.position()
	local g = Gps.current()
	return string.format("cash=%d tut=%s heat=%d seen=%s car=%s mph=%d hp=%s pos=%s goal=%s dist=%s left=%d crashes=%d stuck=%d top=%d draft=%.1f", State.data.cash or -1, tostring(State.data.tut), State.heat(), tostring(me:GetAttribute("Seen")),
		car and car:GetAttribute("CarId") or "none", Drive.mph, tostring(car and car:GetAttribute("Hp")), pos and string.format("%d,%d,%d", pos.X, pos.Y, pos.Z) or "?", g and g.title or "none",
		g and g.pos and pos and tostring(math.floor((g.pos - pos).Magnitude)) or "-", Gps.left, bot.crashes, bot.stuck, bot.top, bot.draft or 0)
end
-- acceleration, braking, cornering and how much the body moves, on a flat straight
local function bench()
	local car = State.driving
	if not car then return "no car" end
	local root, t = car.PrimaryPart, Drive.touch
	local out = { car:GetAttribute("CarId") }
	for k in t do t[k] = false end
	task.wait(1)
	local rest = math.deg(math.asin(root.CFrame.LookVector.Y))
	t.gas = true
	local t0, a60, a100, pitch = os.clock(), nil, nil, 0
	while os.clock() - t0 < 9 do
		RunService.PostSimulation:Wait()
		pitch = math.max(pitch, math.deg(math.asin(root.CFrame.LookVector.Y)) - rest)
		if not a60 and Drive.mph >= 60 then a60 = os.clock() - t0 end
		if not a100 and Drive.mph >= 100 then a100 = os.clock() - t0 end
	end
	table.insert(out, string.format("0-60 %.1f 0-100 %.1f at 9s %d squat %.1f", a60 or -1, a100 or -1, Drive.mph, pitch))
	t.gas, t.brake = false, true
	local p0, v0, dive = root.Position, Drive.mph, 0
	t0 = os.clock()
	while Drive.mph > 4 and os.clock() - t0 < 8 do RunService.PostSimulation:Wait() dive = math.min(dive, math.deg(math.asin(root.CFrame.LookVector.Y)) - rest) end
	table.insert(out, string.format("brakes %d mph in %d studs %.1fs dive %.1f", v0, (root.Position - p0).Magnitude, os.clock() - t0, dive))
	t.brake = false
	return table.concat(out, " | ")
end
local function corner()
	local car = State.driving
	local root, t = car.PrimaryPart, Drive.touch
	for k in t do t[k] = false end
	t.gas = true
	while Drive.mph < 45 do RunService.PostSimulation:Wait() end
	t.right = true
	local roll, slip, g, n, t0 = 0, 0, 0, 0, os.clock()
	while os.clock() - t0 < 3 do
		RunService.PostSimulation:Wait()
		t.gas = Drive.mph < 50
		roll = math.max(roll, math.abs(math.deg(math.asin(root.CFrame.RightVector.Y))))
		slip = math.max(slip, math.abs(math.deg(Drive.slip)))
		if os.clock() - t0 > 1 then g += math.abs(root.AssemblyAngularVelocity.Y) * root.AssemblyLinearVelocity.Magnitude n += 1 end
	end
	t.right, t.gas = false, false
	t0 = os.clock()
	local settle = nil
	while os.clock() - t0 < 2 do RunService.PostSimulation:Wait() if not settle and math.abs(Drive.slip) < 0.05 and math.abs(root.AssemblyAngularVelocity.Y) < 0.15 then settle = os.clock() - t0 end end
	return string.format("corner: roll %.1f slip %.1f side g %.2f straight again after %.2fs", roll, slip, g / math.max(n, 1) / 196.2, settle or -1)
end
local ctl = Instance.new("BindableFunction")
ctl.Name = "BotCtl"
ctl.Parent = RS
local function run(code)
	if code == "status" then return status() end
	if code:match("^cruise") then
		local n = {}
		for v in code:gmatch("%-?[%d%.]+") do table.insert(n, tonumber(v)) end
		local tour = {}
		for i = 2, #n - 1, 2 do table.insert(tour, Vector3.new(n[i], 0, n[i + 1])) end
		bot.on, bot.path, bot.leg, bot.cruise, bot.crashes, bot.stuck, bot.top = false, nil, 1, n[1] * 1.2, 0, 0, 0
		bot.tour = tour
		return "cruising past " .. #tour .. " places"
	end
	if code == "go" then bot.on = true bot.crashes, bot.stuck, bot.top = 0, 0, 0 return "going" end
	if code == "stop" then stop() return status() end
	if code == "bench" then return bench() end
	if code == "arrows" then
		local pts, hits = Gps.route, {}
		for i = 1, #pts - 1 do
			if (pts[i + 1] - pts[i]).Magnitude > 0.5 and Gps.blocked(pts[i], pts[i + 1]) then
				table.insert(hits, string.format("%d: %d,%d,%d > %d,%d,%d", i, pts[i].X, pts[i].Y, pts[i].Z, pts[i + 1].X, pts[i + 1].Y, pts[i + 1].Z))
			end
			if i > 30 then break end
		end
		return #pts .. " points, " .. #hits .. " through walls " .. table.concat(hits, " | ")
	end
	if code == "corner" then return corner() end
	if code == "nitro" then bot.nitro = not bot.nitro return tostring(bot.nitro) end
	if code:sub(1, 4) == "max " then bot.max = tonumber(code:sub(5)) return "max" end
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
	local word = code:match("^%S+")
	local args = {}
	for p in code:sub(#word + 2):gmatch("%S+") do
		if p == "true" then table.insert(args, true) elseif p == "false" then table.insert(args, false) else table.insert(args, tonumber(p) or p) end
	end
	if word == "ask" then local a, b = Net.ask(table.unpack(args)) return tostring(a) .. " " .. tostring(b) end
	if word == "send" then Net.send(table.unpack(args)) return "sent" end
	if word == "mark" then State.set("waypoint", Vector3.new(args[1], args[2], args[3])) return "marked" end
	if word == "drive" then local r = Drive[args[1]](table.unpack(args, 2)) return "ok " .. tostring(r) end
	if word == "open" then require(M.Hud).open[args[1]]() return "opened" end
	if word == "paint" then for uid, c in State.data.cars do if c.id == args[1] then require(M.Menus).paint(uid) return "paint" end end return "no such car" end
	-- look <from x y z> <at x y z>: a camera of its own. look off: back to the car
	if word == "look" then
		if args[1] == "off" then Drive.photo = nil return "back" end
		Drive.photo = true
		workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
		workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(args[1], args[2], args[3]), Vector3.new(args[4], args[5], args[6]))
		return "looking"
	end
	if word == "phone" then require(M.Phone).page(args[1]) return "page" end
	if word == "close" then require(M.Ui).close() return "closed" end
	if word == "gas" then
		local r, k = State.driving.PrimaryPart, Drive.touch
		k.gas = args[2] ~= "brake"
		if args[2] then k[args[2]] = true end
		task.wait(args[1])
		for n in k do k[n] = false end
		return string.format("%.0f,%.1f,%.0f mph %d", r.Position.X, r.Position.Y, r.Position.Z, Drive.mph)
	end
	if word == "feel" then require(RS.Shared.Config).Feel[args[1]] = args[2] return args[1] .. "=" .. args[2] end
	if word == "scrap" then local n = 0 for _, p in workspace:GetChildren() do if p:IsA("MeshPart") then n += 1 end end return n .. " flying" end
	-- hit <mph> <seconds>: drives into the car called Target and writes down what both do
	if word == "hit" then
		local r, k = State.driving.PrimaryPart, Drive.touch
		local t = nil
		for _ = 1, 40 do t = workspace.Npc:FindFirstChild("Target") if t and t.PrimaryPart then break end task.wait(0.05) end
		if not t then return "target not here" end
		local o = t.PrimaryPart
		r.AssemblyLinearVelocity = r.CFrame.LookVector * args[1] * 1.2
		k.gas = true
		local t0, out = os.clock(), {}
		local yaw0 = select(2, o.CFrame:ToOrientation())
		while os.clock() - t0 < args[2] and o.Parent do
			RunService.PostSimulation:Wait()
			-- steers at it
			local rel = r.CFrame:PointToObjectSpace(o.Position)
			local a = math.atan2(rel.X, -rel.Z)
			k.left, k.right = a < -0.04 and rel.Z < 0, a > 0.04 and rel.Z < 0
			if #out < (os.clock() - t0) / 0.25 then
				local _, y = o.CFrame:ToOrientation()
				table.insert(out, string.format("%d/%d d%d y%d", Drive.mph, o.AssemblyLinearVelocity.Magnitude / 1.2, (o.Position - r.Position).Magnitude, math.deg(y - yaw0)))
			end
		end
		for n in k do k[n] = false end
		return table.concat(out, " | ") .. " dents " .. tostring(t:GetAttribute("Dents"))
	end
	-- pad <mph> <seconds> keys...: starts at a speed, holds keys, reports speed, slip, body roll, pitch, sideways g
	if word == "pad" then
		local r, k = State.driving.PrimaryPart, Drive.touch
		for n in k do k[n] = false end
		local h0 = r.CFrame.LookVector
		r.AssemblyLinearVelocity = h0 * args[1] * 1.2
		for i = 3, #args do k[args[i]] = true end
		local t0, out, p0 = os.clock(), {}, r.CFrame
		local lastV, lastT, lat = nil, nil, 0
		while os.clock() - t0 < args[2] do
			local dt = RunService.PostSimulation:Wait()
			local f = Util.flat(r.AssemblyLinearVelocity)
			if lastV and f.Magnitude > 5 then lat += (math.abs(f.Unit:Cross(lastV).Y) / dt - lat) * 0.1 end
			lastV = f
			if #out < (os.clock() - t0) / 0.4 then
				local g = workspace.Gravity
				table.insert(out, string.format("%d/%d/r%.1f/p%.1f/g%.2f", Drive.mph, math.deg(Drive.slip), math.deg(math.asin(r.CFrame.RightVector.Y)), math.deg(math.asin(r.CFrame.LookVector.Y)), lat / g))
			end
		end
		for n in k do k[n] = false end
		local e = p0:PointToObjectSpace(r.Position)
		return table.concat(out, " ") .. string.format(" | moved %.0f ahead %.0f side", -e.Z, e.X)
	end
	-- noise <seconds> keys...: holds pedals and counts every sound that starts, plus how often nitro and gears flip
	if word == "noise" then
		local n, conns, flips, was, gear, gears = {}, {}, 0, Drive.boosting, Drive.gear, 0
		local function see(o) if o:IsA("Sound") then local id = o.SoundId:match("[^/]+$") or "?" n[id] = (n[id] or 0) + 1 end end
		for _, w in { game:GetService("SoundService"), workspace } do table.insert(conns, w.DescendantAdded:Connect(see)) end
		local r = State.driving.PrimaryPart
		for i = 2, #args do Drive.touch[args[i]] = true end
		local t0, slow, spd = os.clock(), nil, {}
		while os.clock() - t0 < args[1] do
			RunService.PostSimulation:Wait()
			if Drive.boosting ~= was then was = Drive.boosting flips += 1 end
			if Drive.gear ~= gear then gear = Drive.gear gears += 1 end
			if #spd < (os.clock() - t0) / 0.5 then table.insert(spd, string.format("%d/%d", Drive.mph, math.deg(Drive.slip))) end
		end
		for i = 2, #args do Drive.touch[args[i]] = false end
		for _, c in conns do c:Disconnect() end
		local t = {} for k, v in n do table.insert(t, k .. " x" .. v) end
		return string.format("mph/slip %s | nitro flips %d gear changes %d nitro %d | sounds: %s", table.concat(spd, " "), flips, gears, Drive.nitro, table.concat(t, ", "))
	end
	-- what this device hears: station, song, how loud, how dull
	if word == "radio" then
		if args[1] then require(M.Radio).pick(args[1]) task.wait(2.5) end
		local st, a, h = require(M.Radio).station(), game:GetService("SoundService").Radio, game:GetService("SoundService").Chase
		return string.format("%s | %s | radio %.4f at %.0f s, treble %.0f | chase %.4f", st and st.id or "off", require(M.Radio).song(), a.Volume, a.TimePosition, a:FindFirstChildOfClass("EqualizerSoundEffect").HighGain, h.Volume)
	end
	-- keys <seconds> a b c: holds several pedals together
	if word == "keys" then
		for i = 2, #args do Drive.touch[args[i]] = true end
		task.wait(args[1])
		for i = 2, #args do Drive.touch[args[i]] = false end
		return "ok"
	end
	-- hop <up> <forward> <seconds> keys...: throws the car into the air, holds the keys, reports the flight
	if word == "hop" then
		local r, k = State.driving.PrimaryPart, Drive.touch
		for n in k do k[n] = false end
		local names, conn = {}, nil
		if not bot.heard then bot.heard = {} State.on("trick", function(a, b, c) table.insert(bot.heard, a .. " rolls " .. b .. " flips " .. c .. " half spins") end) State.on("crash", function(h) table.insert(bot.heard, "crash " .. math.floor(h)) end) end
		table.clear(bot.heard)
		local y0, peak = r.Position.Y, 0
		r.AssemblyLinearVelocity = r.CFrame.LookVector * args[2] + Vector3.new(0, args[1], 0)
		local t0, landed, low = os.clock(), nil, 1
		while os.clock() - t0 < 7 do
			RunService.PostSimulation:Wait()
			local t = os.clock() - t0
			for i = 4, #args do k[args[i]] = t > 0.12 and t < args[3] + 0.12 end
			peak = math.max(peak, r.Position.Y - y0)
			low = math.min(low, r.CFrame.UpVector.Y)
			if t > 0.3 and not landed and Drive.air == 0 then landed = t end
			if landed and t > landed + 1.2 then break end
		end
		for n in k do k[n] = false end
		return string.format("air %.2fs peak %.0f lowest up %.2f, now up %.2f speed %d hp %s combo %d %s | %s", landed or -1, peak, low, r.CFrame.UpVector.Y, Drive.mph, tostring(State.driving:GetAttribute("Hp")), Drive.combo.score, Drive.combo.label, table.concat(bot.heard, ", "))
	end
	-- weave <mph> <seconds> <hold>: flicks the wheel left and right at speed, reports how much the car slips
	if word == "weave" then
		local r, k = State.driving.PrimaryPart, Drive.touch
		for n in k do k[n] = false end
		r.AssemblyLinearVelocity = r.CFrame.LookVector * args[1] * 1.2
		local t0, slip, turn, p0 = os.clock(), 0, 0, r.CFrame
		while os.clock() - t0 < args[2] do
			RunService.PostSimulation:Wait()
			local phase = math.floor((os.clock() - t0) / args[3]) % 2 == 0
			k.left, k.right, k.gas = phase, not phase, true
			slip = math.max(slip, math.abs(math.deg(Drive.slip)))
			turn = math.max(turn, math.abs(r.AssemblyAngularVelocity.Y))
		end
		for n in k do k[n] = false end
		local t1 = os.clock()
		while os.clock() - t1 < 1.5 do RunService.PostSimulation:Wait() if math.abs(Drive.slip) < 0.03 and math.abs(r.AssemblyAngularVelocity.Y) < 0.1 then break end end
		return string.format("weave at %d mph: slip %.1f deg, turn rate %.2f rad/s, straight after %.2fs, sideways %.0f", args[1], slip, turn, os.clock() - t1, p0:PointToObjectSpace(r.Position).X)
	end
	-- mission <id>: plays a whole mission with the real controls and writes down how long every stage took
	if word == "mission" then
		local Story, Jumps = require(RS.Shared.Story), require(RS.Shared.StuntJumps)
		local Map = require(RS.Shared.MapData)
		local m = Story[args[1]]
		local ask = RS.TestAsk
		local log = {}
		local function say(...) table.insert(log, string.format(...)) end
		if not bot.ears then
			bot.ears = {}
			Net.on("MissionFailed", function(d) bot.ears.fail = d.why end)
			Net.on("MissionPassed", function(d) bot.ears.pass = d end)
		end
		table.clear(bot.ears)
		local ok, why = Net.ask("Mission", m.id)
		if not ok then return "refused: " .. tostring(why) end
		local t0, fails, cur, from = os.clock(), 0, 0, os.clock()
		while not bot.ears.pass and os.clock() - t0 < (args[2] or 300) do
			task.wait(0.1)
			local job = State.job
			if bot.ears.fail then
				say("  FAILED: %s after %.0fs, pos %s", bot.ears.fail, os.clock() - from, tostring(State.position()))
				bot.ears.fail = nil
				fails += 1
				bot.on = false
				if fails > 4 then Net.send("MissionRetry", false) return table.concat(log, "\n") .. "\ngave up" end
				task.wait(1)
				local r0 = os.clock()
				Net.send("MissionRetry", true)
				task.wait(0.5)
				while me:GetAttribute("Moving") or not State.driving do task.wait() if os.clock() - r0 > 12 then break end end
				say("  back in the %s after %.1fs", State.driving and State.driving:GetAttribute("CarId") or "nothing", os.clock() - r0)
				cur = 0
			end
			if job and job.kind == "mission" then
				local st = m.stages[job.stage]
				if job.stage ~= cur then
					if cur > 0 then say("%d %s %.1fs", cur, m.stages[cur].kind, os.clock() - from) end
					cur, from = job.stage, os.clock()
					State.set("waypoint", nil)
					bot.crashes = 0
				end
				local pos = State.position()
				if st.kind == "steal" then
					local d = job.x and Util.dist2(pos, Vector3.new(job.x, 0, job.z)) or 999
					bot.on = d > 21
					if d <= 21 then
						for k in Drive.touch do Drive.touch[k] = false end
						Drive.touch.brake = Drive.mph > 3
						for _, c in workspace.Vehicles:GetChildren() do
							local p = c:GetAttribute("Mission") == m.id and c.PrimaryPart and c.PrimaryPart:FindFirstChild("MissionPrompt")
							if p and State.driving ~= c then p:InputHoldBegin() task.wait(0.5) p:InputHoldEnd() task.wait(1) end
						end
						Drive.touch.brake = false
					end
				elseif st.kind == "escape" then
					if not State.waypoint then
						local best, bd
						for _, r in Map.Resprays do local q = Vector3.new(r.x, r.y, r.z) local d = Util.dist2(q, pos) if not bd or d < bd then best, bd = q, d end end
						State.set("waypoint", best)
					end
					bot.on = true
					if os.clock() - from > 16 then say("  helped out of %d stars", State.heat()) ask:InvokeServer("heat 0") task.wait(1) end
				elseif st.kind == "bomb" then
					if not State.waypoint or Util.dist2(State.waypoint, pos) < 160 then
						bot.lap = (bot.lap or 0) % 4 + 1
						local n = Map.Nodes[({ "R14", "R17", "R25", "R2" })[bot.lap]]
						State.set("waypoint", Vector3.new(n[1], n[3] or 0, n[2]))
					end
					bot.on = true
				elseif st.kind == "jump" then
					bot.on = false
					for k in Drive.touch do Drive.touch[k] = false end
					local j = Jumps[st.id]
					local a = j.base * CFrame.new(0, 3, 165)
					local h = workspace:Raycast(a.Position + Vector3.new(0, 14, 0), Vector3.new(0, -40, 0), groundOnly)
					say("  tp for the jump: %s", tostring(ask:InvokeServer(string.format("tp %.1f %.1f %.1f %.1f", a.X, h and h.Position.Y + 2.4 or a.Y, a.Z, j.yaw))))
					task.wait(1.5)
					local r = State.driving and State.driving.PrimaryPart
					if r then
						r.AssemblyLinearVelocity = r.CFrame.LookVector * 145
						Drive.touch.gas = true
						local w = os.clock()
						while State.job and State.job.stage == cur and os.clock() - w < 9 do task.wait() end
						Drive.touch.gas = false
					end
				else
					bot.on = true
				end
				bot.ram = st.kind == "chase"
			end
		end
		bot.ram = false
		stop()
		State.set("waypoint", nil)
		local d = bot.ears.pass
		if not d then Net.send("MissionQuit") task.wait(4) end
		say("%d %s %.1fs", cur, m.stages[cur] and m.stages[cur].kind or "?", os.clock() - from)
		return m.name .. (d and string.format(": PASSED in %.1fs, %s, $%d", d.time, Story.medals[d.medal], d.pay) or ": NOT DONE, stage " .. cur) .. "\n" .. table.concat(log, "\n")
	end
	if word == "rec" then
		local root, out, last, ups, jump, prev, t0 = State.driving.PrimaryPart, {}, Drive.gear, 0, 0, Drive.rpm, os.clock()
		local v, tt = {}, {}
		Drive.touch.gas = true
		while os.clock() - t0 < args[1] do
			RunService.Heartbeat:Wait()
			if Drive.gear ~= last then table.insert(out, string.format("%.1fs>%s at %d", os.clock() - t0, Drive.gear, Drive.mph)) last = Drive.gear end
			jump = math.max(jump, math.abs(Drive.rpm - prev)) prev = Drive.rpm
			local sum = 0
			for i = 1, 3 do local s = root:FindFirstChild("Engine" .. i) if s then sum += s.PlaybackLoudness * s.Volume end end
			table.insert(v, sum) table.insert(tt, os.clock() - t0)
		end
		Drive.touch.gas = false
		local mean = 0 for _, x in v do mean += x end mean /= #v
		local best, bf = 0, 0
		for f = 4, 28, 0.5 do
			local a, b = 0, 0
			for i, x in v do a += (x - mean) * math.cos(6.2832 * f * tt[i]) b += (x - mean) * math.sin(6.2832 * f * tt[i]) end
			local m = 2 * math.sqrt(a * a + b * b) / #v / mean
			if m > best then best, bf = m, f end
		end
		return string.format("%s: %s | biggest rev step per frame %.3f | loud %.0f beating %.3f at %.1f/s", State.driving:GetAttribute("CarId"), table.concat(out, " "), jump, mean, best, bf)
	end
	if word == "trail" then
		local root, k = State.driving.PrimaryPart, Drive.touch
		local tow = State.driving:FindFirstChild("Towed")
		local r = tow and tow.PrimaryPart
		for n in k do k[n] = false end
		for i = 2, #args do k[args[i]] = true end
		local t0, most, roll, off, shake, last, s0 = os.clock(), 0, 0, 0, 0, nil, root.Position
		while os.clock() - t0 < args[1] do
			RunService.PostSimulation:Wait()
			if r then
				local rel = root.CFrame:ToObjectSpace(r.CFrame)
				local a = math.deg(math.atan2(rel.LookVector.X, -rel.LookVector.Z))
				if math.abs(a) > math.abs(most) then most = a end
				roll = math.max(roll, math.abs(math.deg(math.asin(r.CFrame.RightVector.Y))))
				off = math.max(off, (root.Hook.WorldPosition - r.Nose.WorldPosition).Magnitude)
				if last then shake = math.max(shake, math.abs(a - last)) end
				last = a
			end
		end
		for n in k do k[n] = false end
		return string.format("%d mph, went %d, angle now %.0f most %.0f, trailer rolls %.1f, hook gap %.2f, jerk %.2f, truck pitch %.1f", Drive.mph, (root.Position - s0).Magnitude, last or 0, most, roll, off, shake, math.deg(math.asin(root.CFrame.LookVector.Y)))
	end
	-- film <shots...>: see Film
	if word == "film" then
		local names = {}
		for n in code:gmatch("%S+") do table.insert(names, n) end
		table.remove(names, 1)
		return require(RS.Film).roll(names)
	end
	if word == "race" then
		local got, t0 = nil, os.clock()
		local g = Gps.goal()
		local pad = workspace.RaceStarts[args[1]]
		pad.ProximityPrompt:InputHoldBegin() task.wait(0.5) pad.ProximityPrompt:InputHoldEnd()
		while not Gps.race and os.clock() - t0 < 2 do task.wait() end
		if not Gps.race then task.spawn(require(M.Boost).race, require(RS.Shared.Races)[args[1]]) end -- no picture, no prompt
		while not Gps.race and os.clock() - t0 < 8 do task.wait() end
		if not Gps.race then return "did not start" end
		local r = Gps.race
		while workspace:GetServerTimeNow() < r.at do task.wait() end
		bot.crashes, bot.stuck, bot.top, bot.on = 0, 0, 0, true
		t0 = os.clock()
		local splits = {}
		local last = 1
		while Gps.race and os.clock() - t0 < r.race.gold * 3 do
			task.wait()
			if Gps.race and Gps.race.i ~= last then last = Gps.race.i table.insert(splits, string.format("%.1f", os.clock() - t0)) end
		end
		local t = os.clock() - t0
		stop()
		return string.format("%s in %s: %.1f s (points %d of %d) crashes %d stuck %d top %d mph | %s", args[1], State.driving and State.driving:GetAttribute("CarId") or "?", t, last, #r.race.points, bot.crashes, bot.stuck, bot.top, table.concat(splits, " "))
	end
	if word == "rest" then
		local r = State.driving.PrimaryPart
		local p0 = r.Position
		task.wait(args[1])
		return tostring(r.Position - p0) .. " up " .. tostring(r.CFrame.UpVector)
	end
	if word == "calls" then local s = "" for _, c in State.calls do s ..= string.format("%d %s %s %s pay %d at %d,%d,%d\n", c.id, c.kind, c.state, c.title, c.pay, c.x, c.y, c.z) end return s end
	if word == "pick" then Gps.picked = args[1] return "picked" end
	return "?"
end
ctl.OnInvoke = function(code)
	local ok, r = pcall(run, code)
	return ok and r or "ERROR " .. tostring(r)
end
print("BOT ready")
