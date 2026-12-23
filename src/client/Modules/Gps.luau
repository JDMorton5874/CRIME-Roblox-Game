--[[
	Gps: decides where the player should go next, paints arrows on the road to it and draws the small map.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Races = require(Shared.Races)
local Roads = require(Shared.Roads)
local Util = require(Shared.Util)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local C = Ui.color
local Gps = {}

Gps.race = nil :: any -- { race, i } while a time trial is running
Gps.crate = nil :: any -- { pos, lands }
Gps.route = {} :: { Vector3 }
Gps.left = 0 -- distance along the road to the goal

local PICTURE = { id = "rbxassetid://99764273664362", x = -1560, z = -1560, size = 3200, px = 1024 }
Gps.picture = PICTURE

local kindIcon = { runner = 0x1F694, fire = 0x1F525, medical = 0x1FA79, tow = 0x1FA9D }
local function emoji(code: number): string
	return utf8.char(code)
end
Gps.emoji = emoji

-- ------------------------------------------------------------- goals

local function firstCar()
	for _, e in State.hot do
		if e.only == me.UserId and e.state == "listed" then
			return e
		end
	end
	return nil
end

-- What the player should do now: { title, detail, pos, color, ends, pay }
function Gps.goal(): any
	if Gps.race then
		local r = Gps.race
		return { title = r.race.name, detail = "Checkpoint " .. r.i .. " of " .. #r.race.points, pos = r.race.points[r.i], color = C.amber, race = true }
	end
	local job = State.job
	if job then
		return { title = job.title, detail = job.place, pos = V3(job.x, job.y or 0, job.z), color = C.good, ends = job.ends, pay = job.pay }
	end
	local team = State.team()
	local pos = State.position()
	if State.waypoint then
		return { title = "Your marker", detail = Roads.area(State.waypoint), pos = State.waypoint, color = C.blue }
	end
	if team ~= "Street" then
		local best, bd = nil, math.huge
		for _, c in State.calls do
			if c.state == "open" and pos then
				local d = Util.dist2(pos, V3(c.x, 0, c.z))
				if c.id == Gps.picked then
					d = -1
				end
				if d < bd then
					best, bd = c, d
				end
			end
		end
		if best then
			return { title = best.title, detail = best.detail, pos = V3(best.x, best.y or 0, best.z), color = C.amber, pay = best.pay, call = best }
		end
		return { title = "On duty", detail = "Waiting for the next call" }
	end
	local d = State.data
	if d.tut == 1 then
		local e = firstCar()
		if e then
			return { title = "Boost the " .. Cars.get(e.car).name, detail = "It's parked in Old Town. Pull up next to it.", pos = V3(e.x, e.y, e.z), color = C.amber, pay = e.pay }
		end
	elseif d.tut == 3 then
		local n = me:GetAttribute("Garage")
		if n then
			return { title = "Check out your garage", detail = "Garage Row, number " .. n .. ". Cars on show earn rent.", pos = (Map.garage(n) * CFrame.new(0, 0, -14)).Position, color = C.amber }
		end
	elseif d.tut == 4 then
		local cost = Cars.get("Kitsune").price
		if (d.cash or 0) >= cost then
			return { title = "Buy your second car", detail = "The Kitsune is waiting at County Auto Mall.", pos = V3(-157, 0, 350), color = C.amber }
		end
		return { title = "Earn " .. Util.short(cost - (d.cash or 0)) .. " more", detail = "Boost anything on the Hot List for the Kitsune." }
	end
	return nil
end

-- ------------------------------------------------------------- blips

-- Everything worth showing on a map: { pos, icon, color, name, edge }
function Gps.blips(): { any }
	local out = {}
	local function add(pos, icon, color, name, edge, size)
		table.insert(out, { pos = pos, icon = icon, color = color, name = name, edge = edge, size = size })
	end
	local team = State.team()
	local heat = State.heat()
	if team == "Street" then
		for _, e in State.hot do
			if e.state == "listed" and (not e.only or e.only == me.UserId) then
				add(V3(e.x, e.y, e.z), tostring(e.tier), Config.Classes[Cars.get(e.car).class].color, "Tier " .. e.tier .. ": " .. Cars.get(e.car).full .. ", " .. Util.short(e.pay), false, 22)
			end
		end
		add(V3(14, 0, -40), emoji(0x1F52B), rgb(70, 72, 80), "The Loadout")
		if heat > 0 then
			for _, r in Map.Resprays do
				add(V3(r.x, r.y, r.z), emoji(0x1F3A8), rgb(255, 72, 120), r.name, true)
			end
		end
	else
		for _, c in State.calls do
			if c.state == "open" then
				add(V3(c.x, c.y, c.z), emoji(kindIcon[c.kind] or 0x2757), C.amber, c.title, true, 24)
			end
		end
	end
	local n = me:GetAttribute("Garage")
	if n then
		add(Map.garage(n).Position, emoji(0x1F3E0), C.sign, "Your garage", true)
	end
	for _, q in { { "AutoMall", 0x1F697 }, { "Gallery", 0x1F697 }, { "Atelier", 0x1F697 }, { "Tuner", 0x1F527 }, { "PoliceHQ", 0x1F46E }, { "Hospital", 0x1F3E5 } } do
		local p = Map.Places[q[1]]
		add(V3(p.x, 0, p.z), emoji(q[2]), rgb(60, 68, 80), p.name)
	end
	add(V3(-880, 0, 120), emoji(0x1F692), rgb(60, 68, 80), "Rescue 18")
	add(V3(-400, 0, 920), emoji(0x1F69B), rgb(60, 68, 80), "Rustport Towing")
	for _, r in Races.list do
		add(V3(r.x, r.y, r.z), emoji(0x1F3C1), rgb(60, 68, 80), r.name)
	end
	if Gps.crate then
		add(Gps.crate.pos, emoji(0x1F4E6), rgb(150, 96, 40), "Crate drop", true, 24)
	end
	for _, p in Players:GetPlayers() do
		if p ~= me then
			local root = p.Character and p.Character.PrimaryPart
			if root then
				local h = p:GetAttribute("Heat") or 0
				local pt = p:GetAttribute("Team")
				if team == "Police" and h > 0 then
					add(root.Position, "!", C.red, p.DisplayName .. ", " .. h .. " stars", true, 22)
				elseif pt == "Police" and heat > 0 then
					add(root.Position, "", C.blue, p.DisplayName, true, 14)
				else
					add(root.Position, "", rgb(230, 234, 240), p.DisplayName, false, 10)
				end
			end
		end
	end
	if heat > 0 then
		local blink = os.clock() * 3 % 1 < 0.5
		local npc = workspace:FindFirstChild("Npc")
		for _, m in npc and npc:GetChildren() or {} do
			if m:GetAttribute("Role") == "cop" and m.PrimaryPart and not m:GetAttribute("Wrecked") then
				add(m.PrimaryPart.Position, "", blink and C.blue or C.red, "Cruiser", true, 13)
			end
		end
	end
	return out
end

-- ------------------------------------------------------ road arrows

local arrows = {}
local ARROWS = 13
local function makeArrow()
	local parts = {}
	for i = 1, 2 do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.Neon
		p.Size = V3(5.4, 0.12, 1.5)
		p.Transparency = 1
		p.Parent = workspace.CurrentCamera
		parts[i] = p
	end
	return parts
end

local goalNow: any = nil
local routeAt = 0
local routeFor: Vector3? = nil

local function rebuild(pos: Vector3)
	local g = Gps.goal()
	goalNow = g
	if not g or not g.pos then
		Gps.route = {}
		Gps.left = 0
		return
	end
	if g.race then
		local r = Gps.race
		Gps.route = { pos, g.pos, r.race.points[r.i + 1] }
		if #r.race.points > 3 then
			Gps.route = Roads.route(pos, g.pos)
		end
	else
		Gps.route = Roads.route(pos, g.pos)
	end
	routeFor = g.pos
	Gps.left = Roads.length(Gps.route)
end

function Gps.current(): any
	return goalNow
end

local function drawArrows(pos: Vector3)
	local show = State.setting("arrows", true) and goalNow and goalNow.pos and #Gps.route > 2 and State.driving ~= nil
	local pts = Gps.route
	local placed = 0
	if show then
		local color = goalNow.color or C.good
		-- where on the line are we
		local at, bd = 1, math.huge
		for i = 1, math.min(#pts - 1, 26) do
			local d = Util.dist2(pts[i], pos)
			if d < bd then
				at, bd = i, d
			end
		end
		if bd < 130 then
			local phase = os.clock() * 26 % 26
			local want = 16 + phase
			local walked = 0
			for i = at, #pts - 1 do
				local a, b = pts[i], pts[i + 1]
				local len = (b - a).Magnitude
				while len > 0.1 and want <= walked + len and placed < ARROWS do
					placed += 1
					local p = a:Lerp(b, (want - walked) / len)
					local dir = (b - a).Unit
					local cf = CFrame.lookAt(p + V3(0, 0.55, 0), p + V3(0, 0.55, 0) + dir)
					local pair = arrows[placed]
					local fade = math.clamp((want - 16) / 26, 0, 1) * (1 - math.clamp((want - 210) / 110, 0, 1))
					for s = 1, 2 do
						local sign = s == 1 and -1 or 1
						pair[s].CFrame = cf * CFrame.new(sign * 2, 0, 1) * CFrame.Angles(0, math.rad(-sign * 36), 0)
						pair[s].Transparency = 1 - 0.72 * fade
						pair[s].Color = color
					end
					want += 26
				end
				walked += len
				if placed >= ARROWS then
					break
				end
			end
		end
	end
	for i = placed + 1, ARROWS do
		if arrows[i][1].Transparency < 1 then
			arrows[i][1].Transparency, arrows[i][2].Transparency = 1, 1
		end
	end
end

-- ------------------------------------------------------ goal marker

local beacon, ring, tag
local function drawBeacon(pos: Vector3)
	local g = goalNow
	local on = g ~= nil and g.pos ~= nil
	beacon.Transparency = on and 0.72 or 1
	ring.Transparency = on and 0.55 or 1
	tag.Enabled = on
	if on then
		local d = (g.pos - pos).Magnitude
		local wide = math.clamp(d / 60, 1.4, 14)
		beacon.Size = V3(500, wide, wide)
		beacon.CFrame = CFrame.new(g.pos + V3(0, 250, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beacon.Color = g.color
		local r = (g.race and Gps.race.race.radius * 1.1 or 26) * (1 + math.sin(os.clock() * 3) * 0.04)
		ring.Size = V3(0.3, r, r)
		ring.CFrame = CFrame.new(g.pos + V3(0, 0.7, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Color = g.color
		tag.Text.Text = d > 90 and math.floor((Gps.left > 0 and Gps.left or d) / 5.3) .. " yd" or "HERE"
		tag.Text.TextColor3 = g.color
	end
end

function Gps.start()
	for i = 1, ARROWS do
		arrows[i] = makeArrow()
	end
	local function tube(t)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.Neon
		p.Transparency = t
		p.Parent = workspace.CurrentCamera
		return p
	end
	beacon, ring = tube(1), tube(1)
	local at = Instance.new("Attachment")
	at.Position = V3(-232, 0, 0)
	at.Parent = beacon
	tag = Ui.new("BillboardGui", { Name = "GoalTag", Adornee = at, Size = UDim2.fromOffset(120, 34), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, ResetOnSpawn = false, Parent = me.PlayerGui })
	Ui.label("", 22, { Name = "Text", FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), TextStrokeTransparency = 0.4, Parent = tag })

	local function soon()
		routeAt = 0
	end
	for _, k in { "job", "waypoint", "calls", "tut", "hot", "team", "race", "cash" } do
		State.on(k, soon)
	end
	RunService.PreRender:Connect(function()
		local pos = State.position()
		if not pos or not State.ready then
			return
		end
		local now = os.clock()
		if now > routeAt then
			routeAt = now + 0.9
			rebuild(pos)
			if State.waypoint and Util.dist2(pos, State.waypoint) < 40 then
				State.set("waypoint", nil)
			end
		end
		drawArrows(pos)
		drawBeacon(pos)
	end)
end

return Gps
