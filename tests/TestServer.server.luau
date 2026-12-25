-- TestServer: helpers for playtests only.
local S = game:GetService("ServerScriptService").Services
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local R = {}
for _, m in S:GetChildren() do R[m.Name] = require(m) end
local Teams = require(RS.Shared.Teams)
local cmd = {}
function cmd.tp(p, x, y, z, yaw)
	local m = R.Vehicles.of(p)
	local cf = CFrame.new(tonumber(x), tonumber(y), tonumber(z)) * CFrame.Angles(0, math.rad(tonumber(yaw or 0)), 0)
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Include
	o.FilterDescendantsInstances = { workspace.Map }
	o.RespectCanCollide = true
	local roof = workspace:Raycast(cf.Position + Vector3.new(0, 1, 0), Vector3.new(0, 80, 0), R.Vehicles.groundParams)
	if #workspace:GetPartBoundsInBox(cf + Vector3.new(0, 3.4, 0), Vector3.new(9, 3, 20), o) > 0 or (roof and not p:GetAttribute("AllowRoof")) then
		return "REFUSED: something solid is there"
	end
	if m then
		pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
		R.Vehicles.place(m, cf)
		return "car moved"
	end
	R.Heat.move(p, cf)
	return "moved"
end
function cmd.cash(p, n) return tostring(R.Economy.give(p, tonumber(n), "Test")) end
function cmd.level(p, team, n)
	local need = 0
	for i = 1, tonumber(n) - 1 do need += Teams.need(i) end
	R.Data.get(p).xp[team] = need
	R.Data.touch(p, "xp")
	p:SetAttribute("Level", tonumber(n))
	R.Crews.equip(p)
	return "level set"
end
function cmd.heat(p, n) R.Heat.clear(p) if tonumber(n) > 0 then R.Heat.add(p, tonumber(n)) end return "heat " .. R.Heat.get(p) end
function cmd.clock(_, t)
	workspace:SetAttribute("FreezeClock", t ~= "run" or nil)
	if t ~= "run" then game:GetService("Lighting").ClockTime = tonumber(t) end
	return "clock " .. t
end
function cmd.tut(p, n) R.Data.get(p).tut = tonumber(n) R.Data.touch(p, "tut") return "tut" end
function cmd.hot()
	local t = {}
	for _, m in R.Vehicles.folder:GetChildren() do
		if m:GetAttribute("Kind") == "hot" and m.PrimaryPart then
			local q = m.PrimaryPart.Position
			table.insert(t, string.format("%s tier %s at %d,%d,%d only=%s by=%s", m:GetAttribute("CarId"), tostring(m:GetAttribute("Tier")), q.X, q.Y, q.Z, tostring(m:GetAttribute("Only")), tostring(m:GetAttribute("BoostedBy"))))
		end
	end
	return table.concat(t, "\n")
end
function cmd.save(p) return game:GetService("HttpService"):JSONEncode(R.Data.get(p)) end
function cmd.npcs()
	local t = {}
	for _, u in R.Npc.units do
		local q = u.root.Position
		table.insert(t, string.format("%s %s %d,%d,%d v=%d hp=%d", u.kind, u.model:GetAttribute("CarId"), q.X, q.Y, q.Z, u.root.AssemblyLinearVelocity.Magnitude / 1.2, u.hp))
	end
	return table.concat(t, "\n")
end
function cmd.kill(p) p.Character:FindFirstChildOfClass("Humanoid").Health = 0 return "ok" end
function cmd.fix(p) local m = R.Vehicles.of(p) if m then R.Vehicles.fix(m) return "fixed" end return "no car" end
function cmd.hurt(p, n) local m = R.Vehicles.of(p) R.Vehicles.hurt(m, tonumber(n)) return tostring(m:GetAttribute("Hp")) end
function cmd.flat(p) return tostring(R.Vehicles.flat(R.Vehicles.of(p), 14)) end
function cmd.gun(p, id) R.Data.get(p).guns[id] = true R.Data.touch(p, "guns") R.Crews.equip(p) return "gun" end
-- a car to test with, right here: own <id>
function cmd.car(p, id)
	local pos = R.Vehicles.position(p)
	local m = R.Vehicles.spawn({ id = id, cf = CFrame.new(pos + Vector3.new(8, 0, 0)), kind = "own", owner = p, title = id })
	R.Vehicles.remove(R.Vehicles.out(p))
	R.Vehicles.setOut(p, m)
	task.wait(0.3)
	R.Vehicles.sit(p, m, "DriverSeat")
	return "spawned"
end
-- puts the car somewhere without any check, the way the game itself would: force x y z yaw
function cmd.force(p, x, y, z, yaw)
	local cf = CFrame.new(tonumber(x), tonumber(y), tonumber(z)) * CFrame.Angles(0, math.rad(tonumber(yaw or 0)), 0)
	pcall(function() p:RequestStreamAroundAsync(cf.Position, 5) end)
	R.Vehicles.place(R.Vehicles.of(p), cf)
	return "forced " .. tostring(R.Vehicles.under(cf.Position))
end
function cmd.where(p) local m = R.Vehicles.of(p) return m and tostring(m.PrimaryPart.Position) .. " under " .. tostring(R.Vehicles.under(m.PrimaryPart.Position)) or "no car" end
-- the stolen car has to go to drop-off number n now
function cmd.drop(p, n)
	local d = require(RS.Shared.MapData).DropOffs[tonumber(n)]
	return R.HotList.move(p, d) and d.name or "no hot car"
end
-- puts any message on the screen: show <name> <what comes with it as a JSON list>. Never require Net in a test call on the
-- server instead: a second copy of it takes all the answers away from the game
function cmd.show(p, name, ...)
	require(RS.Shared.Net).send(p, name, table.unpack(game:GetService("HttpService"):JSONDecode(table.concat({ ... }, " "))))
	return name
end
function cmd.eject(p) R.Vehicles.eject(p) return "out" end
function cmd.calls() local t = {} for _, c in R.Calls.list() do table.insert(t, c.id .. " " .. c.team .. " " .. c.kind .. " " .. c.state .. " " .. tostring(c.pos)) end return table.concat(t, "\n") end
function cmd.hold(p) -- finishes the closest prompt as if the player held it
	local best, bd = nil, 20
	local pos = p.Character.PrimaryPart.Position
	for _, d in workspace:GetDescendants() do
		if d:IsA("ProximityPrompt") and d.Enabled then
			local part = d.Parent
			local q = part:IsA("BasePart") and part.Position or part:IsA("Attachment") and part.WorldPosition
			if q and (q - pos).Magnitude < bd then best, bd = d, (q - pos).Magnitude end
		end
	end
	return best and best:GetFullName() .. " " .. best.ActionText or "nothing near"
end
-- puts the player in their own car, wherever that is
function cmd.sit(p) local m = R.Vehicles.out(p) if not m then return "no car" end R.Vehicles.sit(p, m, "DriverSeat") return "sat" end
-- goes to where a call is and stands next to it: goto <id> <distance>
function cmd.call(p, id, away)
	for _, c in R.Calls.list() do
		if c.id == tonumber(id) then
			local pos = c.hidden or c.pos
			if R.Vehicles.of(p) then R.Vehicles.place(R.Vehicles.of(p), CFrame.new(pos + Vector3.new(tonumber(away or 12), 2.5, 0))) else p.Character:PivotTo(CFrame.new(pos + Vector3.new(tonumber(away or 5), 4, 0))) end
			return c.kind
		end
	end
	return "no call"
end
function cmd.hiker(p) R.Calls.medical(R.Vehicles.position(p), 1, { spot = require(RS.Shared.MapSpots).wild[1], title = "Lost in the desert", detail = "Test", pay = 5000, xp = 150, lost = Vector3.new(40, 0, 30), radius = 110 }) return "hiker" end
function cmd.equip(p, name) local h = p.Character:FindFirstChildOfClass("Humanoid") for _, t in p.Backpack:GetChildren() do if t:GetAttribute("Gear") == name then h:EquipTool(t) return "holding" end end return "not in bag" end
function cmd.hp(p) local h = p.Character:FindFirstChildOfClass("Humanoid") return h.Health .. "/" .. h.MaxHealth end
function cmd.errors() local t = {} for _, e in game:GetService("LogService"):GetLogHistory() do if e.messageType ~= Enum.MessageType.MessageOutput and not e.message:find("do_not_fallback") and not e.message:find("TexturePack") and not e.message:find("badgeId") then table.insert(t, e.message:sub(1, 400)) end end return table.concat(t, "\n") end
local f = Instance.new("BindableFunction")
f.Name = "TestCtl"
f.Parent = game:GetService("ServerStorage")
f.OnInvoke = function(line)
	local parts = line:split(" ")
	local p = Players:GetPlayers()[1]
	local fn = cmd[parts[1]]
	if not fn then return "no such command" end
	local ok, r = pcall(fn, p, table.unpack(parts, 2))
	return ok and r or "ERROR " .. tostring(r)
end
local ask = Instance.new("RemoteFunction")
ask.Name = "TestAsk"
ask.OnServerInvoke = function(_, line) return f:Invoke(line) end
ask.Parent = RS
-- chase helpers: puts my car behind the runner of call <id>
function cmd.behind(p, id, gap)
	for _, c in R.Calls.list() do
		if c.id == tonumber(id) and c.unit then
			local r = c.unit.root
			local at = r.CFrame * CFrame.new(0, 0, tonumber(gap or 40))
			local flat = CFrame.lookAt(at.Position, at.Position + r.CFrame.LookVector * Vector3.new(1, 0, 1))
			local hit = R.Vehicles.ground(at.Position)
			R.Vehicles.place(R.Vehicles.of(p), flat - Vector3.new(0, at.Position.Y - (hit and hit.Position.Y or at.Position.Y), 0))
			return "behind"
		end
	end
	return "no runner"
end
-- puts my car next to the closest car of the county: ram <gap> <side> <turn>
function cmd.ram(p, gap, side, turn)
	local best, bd = nil, math.huge
	for _, m in workspace.Npc:GetChildren() do
		local r = m.PrimaryPart
		if r and m.Name ~= "Old" and r.AssemblyLinearVelocity.Magnitude > 20 then
			local d = (r.Position - R.Vehicles.position(p)).Magnitude
			if d < bd then best, bd = m, d end
		end
	end
	if not best then return "no traffic" end
	for _, m in workspace.Npc:GetChildren() do if m.Name == "Target" then m.Name = "Old" end end
	local r = best.PrimaryPart
	local look = (r.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Unit
	local at = r.Position - look * tonumber(gap) + look:Cross(Vector3.yAxis) * tonumber(side or 0)
	local hit = R.Vehicles.ground(at)
	local cf = CFrame.lookAt(hit.Position, hit.Position + look) * CFrame.Angles(0, math.rad(tonumber(turn or 0)), 0)
	R.Vehicles.place(R.Vehicles.of(p), cf)
	best.Name = "Target"
	return "behind " .. tostring(best:GetAttribute("CarId")) .. string.format(" doing %.0f", r.AssemblyLinearVelocity.Magnitude / 1.2)
end
local function unitOf(id) for _, c in R.Calls.list() do if c.id == tonumber(id) then return c.unit end end end
-- lays my spike strip 45 studs in front of the runner, the way it drives
function cmd.trap(p, id)
	local u = unitOf(id)
	if not u then return "no runner" end
	local r = u.root
	local v = r.AssemblyLinearVelocity
	local at = r.Position + v.Unit * 45
	local car = R.Vehicles.of(p)
	-- the strip lands behind the car, so the car goes a bit further along the road
	local hit = R.Vehicles.ground(at + v.Unit * 14)
	R.Vehicles.place(car, CFrame.lookAt(hit.Position, hit.Position + v.Unit * Vector3.new(1, 0, 1)))
	return string.format("runner at %.0f mph, hp %d", v.Magnitude / 1.2, u.hp)
end
function cmd.unit(_, id) local u = unitOf(id) return u and string.format("hp %d v %.0f popped %s", u.hp, u.root.AssemblyLinearVelocity.Magnitude / 1.2, tostring(u.popped)) or "gone" end
function cmd.hurtunit(_, id, n) local u = unitOf(id) R.Npc.hurt(u.model, tonumber(n)) return cmd.unit(nil, id) end
-- shield <amount>: how much gets past the shield from the front, the side and behind
function cmd.shield(p, n)
	local root = p.Character.PrimaryPart
	local out = {}
	for _, d in { { "front", Vector3.new(0, 0, -30) }, { "front left", Vector3.new(-20, 0, -25) }, { "side", Vector3.new(30, 0, 0) }, { "behind", Vector3.new(0, 0, 30) } } do
		table.insert(out, d[1] .. " " .. R.Kits.block(p, root.CFrame:PointToWorldSpace(d[2]), tonumber(n)))
	end
	local t = p.Character:FindFirstChildOfClass("Tool")
	return table.concat(out, ", ") .. " hp " .. tostring(t and t:GetAttribute("Hp"))
end
-- every cop twice a second: distance/speed/speed it wants/what it does. film <seconds>
function cmd.film(p, secs)
	local out, t0, share, n = {}, os.clock(), {}, 0
	while os.clock() - t0 < tonumber(secs) do
		task.wait(0.5)
		local pos = R.Vehicles.position(p)
		local row = {}
		for _, u in R.Npc.units do
			if u.kind == "cop" and u.target == p and pos then
				local what = u.hp <= 0 and "wreck" or os.clock() < u.limp and "limp" or (u.back or 0) > 0 and "back" or u.spin and "spin" or u.held and "held" or u.doing or "?"
				local d = (u.root.Position - pos).Magnitude
				table.insert(row, { u.born, string.format("%.0f/%.0f/%.0f/%s%s", d, u.speed, u.go or 0, what, u.blocked and "!" or "") })
				share[what] = share[what] or { 0, 0, 0 }
				share[what][1] += 1 share[what][2] += d share[what][3] += u.speed
				n += 1
			end
		end
		table.sort(row, function(a, b) return a[1] < b[1] end)
		local t = {} for _, r in row do table.insert(t, r[2]) end
		table.insert(out, string.format("%.1f you %.0f | %s", os.clock() - t0, R.Vehicles.speed(p) * 1.2, table.concat(t, "  ")))
	end
	local s = {} for k, v in share do table.insert(s, string.format("%s %.0f%% (away %.0f, speed %.0f)", k, v[1] / n * 100, v[2] / v[1], v[3] / v[1])) end
	table.sort(s)
	return table.concat(s, ", ") .. "\n" .. table.concat(out, "\n")
end
-- how cops follow you, changed while the game runs: tune <key> <number>
function cmd.tune(_, key, n) local T = R.Cops.Tune if key then T[key] = tonumber(n) end local o = {} for k, v in T do table.insert(o, k .. " " .. v) end table.sort(o) return table.concat(o, ", ") end
-- the same for another player on this server: as <number> <command...>
function cmd.as(_, i, word, ...) return cmd[word](Players:GetPlayers()[tonumber(i)], ...) end
-- hangs a car on my hook: hitch <id>
function cmd.hitch(p, id)
	local truck = R.Vehicles.of(p) or R.Vehicles.out(p)
	local old = truck:FindFirstChild("Towed") if old then old:Destroy() end
	local m = RS.Assets.Cars[id]:Clone()
	require(RS.Shared.Cars).paint(m, id, { paint = Color3.fromRGB(200, 40, 40), finish = "Satin" })
	m.DriverSeat:Destroy() m.PassengerSeat:Destroy()
	m.PrimaryPart.Anchored = true
	m:PivotTo(truck.PrimaryPart.CFrame * CFrame.new(0, 0, 32))
	m.Parent = workspace
	return tostring(R.Vehicles.hitch(truck, m))
end
-- throws away open calls until one of this kind turns up: want <kind>
function cmd.want(_, kind)
	local t0 = os.clock()
	while os.clock() - t0 < 100 do
		for _, c in table.clone(R.Calls.list()) do
			if c.state == "open" then
				if c.kind == kind then return tostring(c.id) end
				R.Calls.finish(c)
			end
		end
		task.wait(1)
	end
	return "none"
end
function cmd.story(p, n) R.Data.get(p).story.at = tonumber(n) R.Data.touch(p, "story") return "story " .. n end
-- a purchase as Roblox would report it: buy <key> <purchase id>
function cmd.buy(p, key, id)
	for _, q in require(RS.Shared.Config).Products do
		if q.key == key then return tostring(R.Store.receipt({ PlayerId = p.UserId, ProductId = q.id, PurchaseId = id or tostring(os.clock()) })) end
	end
	return "no such product"
end
function cmd.pass(p, key, on) p:SetAttribute("Pass" .. key, on == "on" or nil) return key .. " " .. tostring(p:GetAttribute("Pass" .. key)) end
-- a car of your own, the way the dealer and the phone do it: own <id>
function cmd.own(p, id)
	local uid = R.Garages.addCar(p, id)
	local at = R.Vehicles.position(p)
	local m, why = R.Vehicles.summon(p, uid, CFrame.new(at.X + 9, 7, at.Z))
	if not m then return "no: " .. tostring(why) end
	task.wait(0.3)
	R.Vehicles.sit(p, m, "DriverSeat")
	return uid
end
function cmd.points(p, id, n) R.Data.get(p).mastery[id] = tonumber(n) R.Data.touch(p, "mastery") return "points" end
function cmd.event(p, kind) task.spawn(R.Events.run, kind) return "event " .. kind end
function cmd.crew(p, n, id, top) return tostring(R.Npc.hunters(p, tonumber(n), id or "Grit", tonumber(top or 112))) end
function cmd.today(p) return game:GetService("HttpService"):JSONEncode(R.Data.get(p).today) end
-- looks at a chase and counts what the cops do wrong: watch <seconds>
function cmd.watch(p, secs)
	local V, Npc = R.Vehicles, R.Npc
	local n, minGap, over, touch, off, back, stops, vy, pvy, seen, sum, around = 0, 99, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local last, log, t0, nextLog = {}, {}, os.clock(), 0
	while os.clock() - t0 < tonumber(secs) do
		task.wait(0.1)
		local pos, m = V.position(p), V.of(p)
		if pos then
			local pv = m and m.PrimaryPart.AssemblyLinearVelocity or Vector3.zero
			pvy = math.max(pvy, pv.Y)
			local list, near = {}, 0
			for _, u in Npc.units do if u.kind == "cop" and u.hp > 0 then table.insert(list, u) end end
			n += 1 sum += #list
			for i, u in list do
				local q, vel = u.root.Position, u.root.AssemblyLinearVelocity
				local d = (q - pos).Magnitude
				if d < 13 then touch += 1 end
				if d < 32 then near += 1 end
				if u.sees then seen += 1 end
				if (u.back or 0) > 0 then back += 1 end
				local g = workspace:Raycast(q + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), V.groundParams)
				if g and g.Instance == workspace.Terrain then off += 1 end
				vy = math.max(vy, vel.Y)
				for k = i + 1, #list do local e = (list[k].root.Position - q).Magnitude minGap = math.min(minGap, e) if e < 11 then over += 1 end end
				if last[u] and last[u] > 40 and vel.Magnitude < 8 then stops += 1 end
				last[u] = vel.Magnitude
			end
			if near >= 3 then around += 1 end
			if os.clock() > nextLog then
				nextLog = os.clock() + 3
				local t = {}
				for _, u in list do table.insert(t, string.format("%d%s@%.0f/%.0f%s%s", u.rank or 0, u.sees and "s" or "-", (u.root.Position - pos).Magnitude, u.root.AssemblyLinearVelocity.Magnitude / 1.6, u.held and "H" or "", u.blocked and "b" or "")) end
				table.insert(log, string.format("%2.0fs *%d me %.0f: %s", os.clock() - t0, p:GetAttribute("Heat") or 0, pv.Magnitude / 1.6, table.concat(t, "  ")))
			end
		end
	end
	return string.format("cops %.1f | nearest pair %.0f, overlapping %d, touching me %d, 3+ around me %d, off road %d of %d, backing %d, dead stops %d, cop rises %.0f, I rise %.0f, seeing %.0f%%\n%s", sum / n, minGap, over, touch, around, off, sum, back, stops, vy, pvy, seen / math.max(sum, 1) * 100, table.concat(log, "\n"))
end
-- the last two and a half seconds of a cop before it hit something or left its line: mishaps <seconds> <how many>
function cmd.mishaps(p, secs, most)
	local Npc = R.Npc
	local t0, out, film, done, n = os.clock(), {}, {}, {}, 0
	while os.clock() - t0 < tonumber(secs) and n < tonumber(most or 4) do
		task.wait(0.12)
		for _, u in Npc.units do
			if u.kind == "cop" and u.target == p then
				local f = film[u] or {}
				film[u] = f
				local q, t = u.root.Position, u.path
				local v = u.root.AssemblyLinearVelocity
				local side = v:Dot(u.dir:Cross(Vector3.new(0, 1, 0)))
				table.insert(f, string.format("%d,%d dir %.2f,%.2f v%.0f side%.0f go%.0f k%.3f %s free%.0f off%.0f push%.1f own%s", q.X, q.Z, u.dir.X, u.dir.Z, u.speed, side, u.go or 0, u.k or 0, u.doing or "?", u.free or -1, t and t.off or -1, u.push or 0, tostring(u.owner ~= nil)))
				if #f > 21 then table.remove(f, 1) end
				local limp = os.clock() < u.limp
				local wide = t and u.doing == "come" and t.off > 15
				if (limp or wide) and not done[u] and #f > 8 then
					done[u] = os.clock()
					n += 1
					local near = {}
					for _, h in workspace:GetPartBoundsInRadius(q, 13) do
						if h.CanCollide and not h:IsDescendantOf(u.model) and not h:IsA("Terrain") then
							local m = h:FindFirstAncestorOfClass("Model")
							local name = (m and m.Name or h.Parent.Name) .. "." .. h.Name
							if not table.find(near, name) and not name:find("Road") then table.insert(near, name) end
						end
					end
					table.insert(out, string.format("--- %.0fs %s stars %s near: %s", os.clock() - t0, limp and "HIT" or "WIDE", tostring(u.stars), table.concat(near, " "):sub(1, 260)))
					for i, l in f do if i % 2 == 1 or i > #f - 6 then table.insert(out, l) end end
				elseif done[u] and os.clock() - done[u] > 5 and not limp then
					done[u] = nil
				end
			end
		end
	end
	return #out == 0 and "no mishaps" or table.concat(out, "\n")
end
-- what a cop was up to whenever it was slow although you were not there: trace <seconds>
function cmd.trace(p, secs)
	local V, Npc = R.Vehicles, R.Npc
	local t0, out, state = os.clock(), {}, {}
	local total, slow, close, why = 0, 0, 0, {}
	while os.clock() - t0 < tonumber(secs) do
		task.wait(0.25)
		local pos, m = V.position(p), V.of(p)
		if pos then
			for _, u in Npc.units do
				if u.kind == "cop" and u.hp > 0 and u.target == p then
					local q = u.root.Position
					local d = (q - pos).Magnitude
					total += 1
					if d < 70 then close += 1 end
					if math.abs(u.speed) < 14 and d > 45 and not u.held then
						slow += 1
						local key = (u.doing or "?") .. (u.back and u.back > 0 and " backing" or u.blocked and " blocked" or os.clock() < u.limp and " limp" or "")
						why[key] = (why[key] or 0) + 1
						if not state[u] and #out < 26 then
							local g = u.goal and (u.goal - q) or Vector3.zero
							local side = u.dir:Cross(Vector3.new(g.X, 0, g.Z))
							table.insert(out, string.format("%.0fs cop%d at %.0f,%.0f,%.0f dir %.1f,%.1f v %.0f %s far %.0f goal ahead %.0f left %.0f k %.3f go %.0f free %.0f queue %d", os.clock() - t0, u.rank or 0, q.X, q.Y, q.Z, u.dir.X, u.dir.Z, u.speed, key, d,
								g.X * u.dir.X + g.Z * u.dir.Z, side.Y, u.k or 0, u.go or 0, u.free or -1, #u.queue))
						end
						state[u] = true
					else
						state[u] = nil
					end
				end
			end
		end
	end
	local w = {}
	for k, n in why do table.insert(w, k .. " " .. n) end
	table.sort(w)
	return string.format("cops looked at %d times: slow for no good reason %d, close to you %d\n%s\n%s", total, slow, close, table.concat(w, ", "), table.concat(out, "\n"))
end
-- a car of the county for crash tests, brakes on: dummy <car or any> <x> <z> <yaw> [mph]
function cmd.dummy(p, id, x, z, yaw, mph)
	local best
	for _, u in R.Npc.units do
		if u.kind == "traffic" and u.hp > 0 and u.model.Name ~= "Dummy" and (id == "any" or u.model:GetAttribute("CarId") == id) then best = u break end
	end
	if not best then return "none" end
	for _, u in R.Npc.units do if u.model.Name == "Dummy" then u.model.Name = "Old" end end
	best.model.Name = "Dummy"
	best.limp, best.hp = os.clock() + 40, 100
	best.model:SetAttribute("Limp", workspace:GetServerTimeNow() + 40)
	best.model:SetAttribute("Dents", nil)
	local hit = R.Vehicles.ground(Vector3.new(tonumber(x), 30, tonumber(z)))
	local cf = CFrame.new(hit.Position) * CFrame.Angles(0, math.rad(tonumber(yaw or 0)), 0)
	best.model:PivotTo(cf * CFrame.new(0, best.model:GetAttribute("RootY") + 0.2, 0))
	best.root.AssemblyAngularVelocity = Vector3.zero
	best.root.AssemblyLinearVelocity = cf.LookVector * tonumber(mph or 0) * 1.2
	return best.model:GetAttribute("CarId") .. string.format(" mass %.0f", best.root.AssemblyMass)
end
function cmd.fire(p) R.Calls.make(p, "fire") return "fire" end
-- one hard blow for the closest cars of the county: wreck <how many> <reach>
function cmd.wreck(p, n, reach)
	local at, list, out = R.Vehicles.position(p), {}, {}
	for _, u in R.Npc.units do
		local d = (u.root.Position - at).Magnitude
		if u.hp > 0 and d < tonumber(reach or 200) then table.insert(list, { u = u, d = d }) end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = 1, math.min(tonumber(n), #list) do
		local u = list[i].u
		R.Npc.hurt(u.model, 500)
		table.insert(out, string.format("%s %s %.0f studs away, burns %s", u.kind, u.model:GetAttribute("CarId"), list[i].d, tostring(u.model:GetAttribute("Burn") ~= nil)))
	end
	return table.concat(out, "\n")
end
print("TEST server ready")
