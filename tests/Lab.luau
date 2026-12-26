--[[
	Lab: what every playtest starts with.
		Server:  return require(game.ServerStorage._Tests.Lab).server()
		Client:  for k, v in require(game.ReplicatedStorage.Lab).client("Vandal") do _G[k] = v end return _G.errs()
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lab = {}

function Lab.server(): string
	task.wait(6)
	local T = game:GetService("ServerStorage")._Tests
	local t = T.TestServer:Clone()
	t.Parent = game:GetService("ServerScriptService")
	t.Enabled = true
	local b = T.TestBot:Clone()
	-- what lies loose in PlayerGui is gone when a character goes down
	local keep = Instance.new("ScreenGui")
	keep.Name, keep.ResetOnSpawn = "Bot", false
	keep.Parent = game.Players:GetPlayers()[1].PlayerGui
	b.Parent = keep
	b.Enabled = true
	T.Lab:Clone().Parent = RS
	T.Film:Clone().Parent = RS
	game.Players:GetPlayers()[1]:SetAttribute("AllowRoof", true) -- tp may go indoors
	task.wait(3)
	return tostring(game.ServerStorage.TestCtl:Invoke("level Street 6"))
end

-- a wall across the runway to run into, at z
function Lab.wall(z: number): string
	local w = Instance.new("Part")
	w.Name, w.Anchored, w.Size, w.Position = "TestWall", true, Vector3.new(60, 14, 4), Vector3.new(1440, 11, z)
	w.Material, w.Color = Enum.Material.Concrete, Color3.fromRGB(150, 150, 146)
	w.Parent = workspace.Map
	return "wall at " .. z
end

-- Picks a first car, waits until the opening is over and hands out the car for the test
function Lab.client(car: string): { [string]: any }
	local me = game.Players.LocalPlayer
	local L = { Net = require(RS.Shared.Net) }
	local ask, bot = RS:WaitForChild("TestAsk"), RS:WaitForChild("BotCtl")
	function L.S(c)
		return ask:InvokeServer(c)
	end
	function L.B(c)
		return bot:Invoke(c)
	end
	-- errors and warnings so far, each once
	function L.errs(): string
		local n, o = {}, {}
		for _, e in game:GetService("LogService"):GetLogHistory() do
			if e.messageType == Enum.MessageType.MessageError or e.messageType == Enum.MessageType.MessageWarning then
				local k = e.message:sub(1, 200)
				n[k] = (n[k] or 0) + 1
			end
		end
		for k, v in n do
			if not k:find("already gave out badgeId") then
				table.insert(o, v .. "x " .. k)
			end
		end
		return #o == 0 and "no errors" or table.concat(o, "\n")
	end
	function L.mine(): Model?
		for _, m in workspace.Vehicles:GetChildren() do
			if m:GetAttribute("Driver") == me.UserId then
				return m
			end
		end
		return nil
	end
	function L.mph(m): number
		return m.PrimaryPart.AssemblyLinearVelocity.Magnitude / 1.2
	end
	function L.dents(m): number
		local d = m:GetAttribute("Dents")
		return d and #d:split(";") or 0
	end
	function L.dummy(): Model?
		return workspace.Npc:FindFirstChild("Dummy")
	end
	-- free camera around a car: angle 0 is in front of it
	function L.shot(m: Model, angle: number, dist: number, high: number)
		local r = m.PrimaryPart
		local p = r.Position
		local dir = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(r.CFrame.LookVector)
		local e = p + dir * dist + Vector3.new(0, high, 0)
		return L.B(string.format("look %.1f %.1f %.1f %.1f %.1f %.1f", e.X, e.Y, e.Z, p.X, p.Y + 0.4, p.Z))
	end
	-- round and round through town
	function L.flee(mph: number?)
		return L.B("cruise " .. (mph or 80) .. " -280 -120 -400 -240 -520 0 -520 200 -640 240 -760 0 -880 -240 -1000 0 -880 240 -640 0 -400 0")
	end
	-- a chase with this many stars, looked at by one of the observers (watch or trace)
	function L.chase(stars: number, observer: string, secs: number, mph: number?): string
		L.S("heat 0")
		task.wait(0.5)
		L.S("tp -280 7 60 0")
		task.wait(1.5)
		L.S("heat " .. stars)
		L.flee(mph)
		local r = L.S(observer .. " " .. secs)
		local s = L.B("status")
		L.B("stop")
		return tostring(r) .. "\n" .. s
	end
	-- Drives from x, z in the direction yaw, holds the gas for secs, and says what the crash did. The test wall stands
	-- at the end of the runway, see wall() in the server part
	function L.ram(name: string, x: number, z: number, yaw: number, mph: number, secs: number): string
		L.S("fix")
		L.S(string.format("tp %d 7 %d %d", x, z, yaw))
		task.wait(1.2)
		local m = L.mine()
		local hp0 = m:GetAttribute("Hp") or 100
		local top, low, after = 0, 999, nil
		local t0 = os.clock()
		local c = RunService.PostSimulation:Connect(function()
			local v = L.mph(m)
			if v > top then
				top, low = v, v
			elseif v < low then
				low = v
			end
			if low < top - 6 and not after then
				after = os.clock()
			end
		end)
		L.B(string.format("pad %d %.1f gas", mph, secs))
		c:Disconnect()
		local now = L.mph(m)
		L.B("pad 5 0.6 brake")
		task.wait(0.4)
		local d = m:GetAttribute("Dents")
		local deep = {}
		for t in (d or ""):gmatch("[^;]+") do
			local n = t:split(",")
			table.insert(deep, n[7] .. ({ " car", " pole", " wall" })[tonumber(n[8]) or 1])
		end
		return string.format("%s: %.0f mph down to %.0f, %.0f at the end, damage %.1f, dents %s", name, top, low, now, hp0 - (m:GetAttribute("Hp") or 100), #deep == 0 and "none" or table.concat(deep, " | "))
	end
	-- what happens every so many seconds while fn runs
	function L.log(every: number, line: () -> string, fn: () -> ()): string
		local out, t0 = {}, os.clock()
		local c = RunService.PostSimulation:Connect(function()
			if #out < (os.clock() - t0) / every then
				table.insert(out, string.format("%.2f ", os.clock() - t0) .. line())
			end
		end)
		fn()
		c:Disconnect()
		return table.concat(out, "\n")
	end

	-- everything on the screen on or off, for pictures
	function L.gui(on: boolean)
		for _, g in me.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") then
				if not on then
					if g:GetAttribute("Was") == nil then
						g:SetAttribute("Was", g.Enabled)
					end
					g.Enabled = false
				elseif g:GetAttribute("Was") ~= nil then
					g.Enabled = g:GetAttribute("Was")
					g:SetAttribute("Was", nil)
				end
			end
		end
	end
	-- where a text is on the screen, in the coordinates mouse clicks use
	function L.find(text: string): string
		for _, o in me.PlayerGui:GetDescendants() do
			if (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text:find(text, 1, true) and o.AbsoluteSize.X > 0 then
				local p = o.AbsolutePosition + o.AbsoluteSize / 2
				return string.format("%s %d %d", o:GetFullName(), p.X, p.Y)
			end
		end
		return "no " .. text
	end
	-- steals the hot car with this name and sends it to garage n: 1 dock, 2 barn, 3 hangar, 4 boneyard
	function L.steal(car: string, n: number): string
		local x, y, z = tostring(L.S("hot")):match(car .. " tier %d+ at (%-?%d+),(%-?%d+),(%-?%d+)")
		if not x then
			return "not on the list"
		end
		if L.mine() then
			L.S("eject")
			task.wait(0.8)
		end
		local r = ""
		for _, o in { { 6.5, 0 }, { -6.5, 0 }, { 6.5, 6 }, { -6.5, 6 }, { 0, 14 }, { 0, -14 } } do
			r = tostring(L.S(string.format("tp %.1f %.1f %.1f 0", x + o[1], y + 2, z + o[2])))
			if not r:find("REFUSED") then
				break
			end
		end
		task.wait(1.6)
		local m
		for _, o in workspace.Vehicles:GetChildren() do
			if o:GetAttribute("Kind") == "hot" and o:GetAttribute("CarId") == car and not o:GetAttribute("BoostedBy") then
				m = o
			end
		end
		if not m then
			return r .. ", not here"
		end
		local id = m:GetAttribute("HotId")
		local a, why = L.Net.ask("BoostStart", id)
		task.wait(1.6)
		local b = L.Net.ask("BoostDone", id)
		task.wait(1)
		return string.format("%s start %s %s done %s, %s to %s", r, tostring(a), tostring(why), tostring(b), car, tostring(L.S("drop " .. n)))
	end
	-- one stunt jump, by id
	local jumped = nil
	RS.Remotes.Event.OnClientEvent:Connect(function(n, d)
		if n == "Stunt" then
			jumped = d
		end
	end)
	-- Up a hill off the road: q = { x, y, z, yaw, rise, steepest }. Does the car get up, how slow does it get, does it turn
	L.hillset = {
		{ 115, 17, -1270, 310, 21, 22 }, { 1580, 7, 952, 250, 19, 28 }, { 2228, 7, 649, 50, 18, 31 }, { 279, 22, -721, 260, 33, 37 }, { 653, 32, -806, 10, 35, 43 },
		{ 2246, 6, 735, 260, 18, 47 }, { 1655, 8, 1284, 230, 49, 40 }, { 1623, 7, 1288, 270, 41, 54 }, { 1246, 96, -679, 90, 50, 52 },
	}
	function L.hill(q: { number }, mph: number, secs: number): string
		L.S("fix")
		L.S(string.format("tp %d %d %d %d", q[1], q[2] + 3, q[3], q[4]))
		task.wait(1.6)
		local r = L.mine().PrimaryPart
		local p0, low, far, up, done, over, off = r.Position, 1e9, 0, 0, nil, 0, 0
		local h0 = CFrame.Angles(0, math.rad(q[4]), 0).LookVector
		local t0 = os.clock()
		local c = RunService.PostSimulation:Connect(function()
			local d = (r.Position - p0):Dot(h0)
			if not done then
				if d > 20 then
					low = math.min(low, r.AssemblyLinearVelocity.Magnitude / 1.2)
				end
				far, up = math.max(far, d), math.max(up, r.Position.Y - p0.Y)
				off = math.max(off, math.deg(math.acos(math.clamp((r.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit:Dot(h0), -1, 1))))
				if d >= 126 then
					done = os.clock() - t0
				end
			end
			if r.CFrame.UpVector.Y < 0.2 then
				over += 1
			end
		end)
		L.B(string.format("pad %d %.1f gas", mph, secs))
		c:Disconnect()
		L.B("pad 5 0.3 brake")
		return string.format("%d deg: up %.0f of %d, slowest %.0f mph, turned %.0f deg, %s%s", q[6], up, q[5], low, off, done and string.format("there after %.1f s", done) or string.format("STUCK at %.0f", far), over > 10 and ", ON ITS ROOF" or "")
	end
	function L.jump(id: string, mph: number?, run: number?): string
		local j = require(RS.Shared.StuntJumps)[id]
		L.S("fix")
		local s = (j.base * CFrame.new(0, 3, run or 95)).Position
		local r = tostring(L.S(string.format("tp %.1f %.1f %.1f %d", s.X, s.Y, s.Z, j.yaw)))
		task.wait(1.1)
		local m = L.mine()
		local p = m and m.PrimaryPart
		if not m or not p then
			return id .. ": no car " .. r
		end
		jumped = nil
		local y0, peak, low = p.Position.Y, 0, 1
		local c = RunService.PostSimulation:Connect(function()
			if p.Parent then
				peak = math.max(peak, p.Position.Y - y0)
				low = math.min(low, p.CFrame.UpVector.Y)
			end
		end)
		L.B(string.format("pad %d 2.6 gas", mph or 100))
		local t0 = os.clock()
		while os.clock() - t0 < 3.4 and not jumped do
			task.wait()
		end
		task.wait(0.9)
		c:Disconnect()
		local e = p.Position
		return string.format("%-7s %s %s | peak %.0f, lowest up %.2f, now %.2f, hp %s, at %.0f %.0f %.0f %s", id, jumped and "landed after" or "NOTHING", jumped and tostring(jumped.far) or "", peak, low, p.CFrame.UpVector.Y, tostring(m:GetAttribute("Hp")), e.X, e.Y, e.Z, r:find("REFUSED") and r or "")
	end
	-- Drives into something at this speed. The parts that come off stop in the air a moment later, and the camera stays
	-- free for pictures until look off
	function L.crash(mph: number, x: number, z: number, yaw: number, secs: number, freeze: number?): string
		L.S("fix")
		L.S(string.format("tp %d 7 %d %d", x, z, yaw))
		task.wait(1.3)
		local m = L.mine()
		local scrap = workspace:WaitForChild("Scrap")
		for _, p in scrap:GetChildren() do
			p:Destroy()
		end
		local got, first, worst, all, n = {}, nil, 0, 0, 0
		local held, stopped = {}, false
		local c = scrap.ChildAdded:Connect(function(p)
			got[p.Name] = (got[p.Name] or 0) + 1
			first = first or os.clock()
			table.insert(held, p)
		end)
		local r = RunService.PostSimulation:Connect(function(dt)
			if first then
				n += 1
				all += dt
				worst = math.max(worst, dt)
				if freeze and not stopped and os.clock() - first > freeze then
					stopped = true
					for _, p in held do
						if p.Parent then
							p.Anchored = true
						end
					end
				end
			end
		end)
		L.B(string.format("pad %d %.1f gas", mph, secs))
		c:Disconnect()
		r:Disconnect()
		local t = {}
		for k, v in got do
			table.insert(t, k .. " x" .. v)
		end
		table.sort(t)
		local p = m and m.PrimaryPart and m.PrimaryPart.Position or Vector3.zero
		L.B(string.format("look %.0f %.0f %.0f %.0f %.0f %.0f", p.X + 20, p.Y + 10, p.Z, p.X, p.Y, p.Z))
		return string.format("%s | hp %.0f dents %d | after the hit %.0f fps, worst frame %.0f ms | car at %.0f %.1f %.0f", table.concat(t, " "), m:GetAttribute("Hp") or 100, L.dents(m), n / math.max(all, 0.001), worst * 1000, p.X, p.Y, p.Z)
	end

	-- a slow connection: milliseconds there and back. Studio keeps this setting, so always end with lag(0)
	function L.lag(ms: number): string
		local n = (settings() :: any):GetService("NetworkSettings")
		n.InboundNetworkMinDelayMs, n.OutboundNetworkMinDelayMs, n.InboundNetworkJitterMs = ms / 2, ms / 2, ms / 8
		task.wait(4)
		return string.format("ping %.0f ms", me:GetNetworkPing() * 1000)
	end

	-- A chase through town, measured: cars that jump on the screen, how often they change hands, and what the server saw
	-- them do wrong (see the command mishaps)
	function L.hunted(secs: number, mph: number, stars: number?): string
		if not L.mine() then
			L.S("own Vandal")
			task.wait(3)
		end
		L.S("fix")
		L.S("heat 0")
		L.S("tp 480 8 0 270")
		task.wait(1.5)
		L.S("heat " .. (stars or 3))
		local seen: string? = nil
		task.spawn(pcall, L.flee, mph)
		task.spawn(function()
			seen = tostring(L.S("mishaps " .. secs .. " 60"))
		end)
		local jumps, near, worst, handed, wobbles, cars, frames = 0, 0, 0, 0, 0, 0, 0
		local last, spin, sim, list = {}, {}, {}, {}
		local c = RunService.PostSimulation:Connect(function(dt)
			frames += 1
			for _, m in workspace.Npc:GetChildren() do
				local r = m:IsA("Model") and m.PrimaryPart
				if r then
					cars += 1
					local v = r.AssemblyLinearVelocity
					if last[m] then
						local off = r.Position - last[m] - v * dt
						if off.Magnitude > 2.5 and off.Magnitude < 300 then
							jumps += 1
							worst = math.max(worst, off.Magnitude)
							local mine = L.mine()
							local d = mine and (mine.PrimaryPart.Position - r.Position).Magnitude or 999
							near += d < 150 and 1 or 0
							table.insert(list, string.format("%.0f studs %s, %.0f away, sim %s", off.Magnitude, off:Dot(v) > 0 and "ahead" or "back", d, tostring(m:GetAttribute("Sim"))))
						end
					end
					last[m] = r.Position
					local w = r.AssemblyAngularVelocity.Y
					if math.abs(w) > 0.25 then
						wobbles += w * (spin[m] or w) < 0 and 1 or 0
						spin[m] = w
					end
					local o = m:GetAttribute("Sim") ~= nil
					handed += sim[m] ~= nil and sim[m] ~= o and 1 or 0
					sim[m] = o
				end
			end
		end)
		local t = os.clock()
		while os.clock() - t < secs + 6 and not seen do
			task.wait(0.25)
		end
		c:Disconnect()
		local kinds, total = {}, 0
		for k in tostring(seen):gmatch("%-%-%- %d+s (%u+)") do
			kinds[k] = (kinds[k] or 0) + 1
			total += 1
		end
		local out = {}
		for k, n in kinds do
			table.insert(out, k .. " " .. n)
		end
		table.sort(out)
		local mine = L.mine()
		L.seen, L.jumps = seen, list
		return string.format("%d s at %d mph, ping %.0f: %.1f cars around, changed hands %d times, jumped %d times (%d within 150 studs, worst %.1f), wobbles %d | mishaps %d: %s | stars %s hp %s", secs, mph, me:GetNetworkPing() * 1000, cars / math.max(frames, 1), handed, jumps, near, worst, wobbles, total, table.concat(out, ", "), tostring(me:GetAttribute("Heat")), tostring(mine and mine:GetAttribute("Hp")))
	end

	-- how close the cruisers stay during a chase through town
	function L.tail(secs: number, mph: number, stars: number): string
		if not L.mine() then
			L.S("own Vandal")
			task.wait(3)
		end
		L.S("fix")
		L.S("heat 0")
		L.S("tp 480 8 0 270")
		task.wait(1.5)
		L.S("heat " .. stars)
		task.spawn(pcall, L.flee, mph)
		local wrong: string? = nil
		task.spawn(function()
			wrong = tostring(L.S("mishaps " .. (secs - 3) .. " 60"))
		end)
		local t0 = os.clock()
		task.wait(6)
		local first, second, n, count, own, sum = 0, 0, 0, 0, 0, { 0, 0, 0 }
		while os.clock() - t0 < secs do
			task.wait(0.25)
			local m = L.mine()
			local root = m and m.PrimaryPart
			if root then
				local d = {}
				for _, c in workspace.Npc:GetChildren() do
					if c:GetAttribute("Role") == "cop" and c.PrimaryPart and not c:GetAttribute("Wrecked") then
						table.insert(d, (c.PrimaryPart.Position - root.Position).Magnitude)
					end
				end
				table.sort(d)
				n += 1
				count += #d
				own += L.mph(m)
				first += d[1] or 500
				second += d[2] or 500
				for i, reach in { 60, 110, 200 } do
					sum[i] += (d[1] or 500) < reach and 1 or 0
				end
			end
		end
		-- what they ran into: you, each other, or something that stands there
		local kinds = { you = 0, cars = 0, things = 0, WIDE = 0 }
		for k, near in tostring(wrong):gmatch("%-%-%- %d+s (%u+)[^:]*:([^\n]*)") do
			if k == "HIT" then
				k = near:find(car, 1, true) and "you" or (near:find("Trunk") or near:find("Building") or near:find("Block %d")) and "things" or "cars"
			end
			kinds[k] += 1
		end
		local hours = count / n * secs / 3600 -- how long all of them drove together
		return string.format("%d s, %d stars, you %.0f mph, ping %.0f: %.1f cruisers, first %.0f studs away, second %.0f, first within 60/110/200: %.0f/%.0f/%.0f %% | hit you %d, cars %d, THINGS %d (%.0f in an hour), WIDE %d | stars now %s, hp %s", secs, stars, own / n, me:GetNetworkPing() * 1000, count / n, first / n, second / n, sum[1] / n * 100, sum[2] / n * 100, sum[3] / n * 100, kinds.you, kinds.cars, kinds.things, kinds.things / hours, kinds.WIDE, tostring(me:GetAttribute("Heat")), tostring(L.mine() and L.mine():GetAttribute("Hp")))
	end

	L.B("ask Starter Pocket")
	local t = os.clock()
	while me:GetAttribute("Opening") ~= nil and os.clock() - t < 80 do
		task.wait(0.5)
	end
	L.opening = os.clock() - t
	L.S("tut 99")
	L.S("heat 0")
	L.S("cash 3000000")
	L.S("own " .. car)
	L.S("clock 12")
	task.wait(1)
	return L
end

return Lab
