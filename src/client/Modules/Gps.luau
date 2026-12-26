--[[
	Gps: decides where the player should go next, paints arrows on the road to it and draws the small map.
]]
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Spots = require(Shared.MapSpots)
local Bays = require(Shared.Bays)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Races = require(Shared.Races)
local Jumps = require(Shared.StuntJumps)
local Story = require(Shared.Story)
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
Gps.event = nil :: any -- the county event, when it happens at places
Gps.crate = nil :: any -- { pos, lands }
Gps.route = {} :: { Vector3 }
Gps.left = 0 -- distance along the road to the goal

-- the county from above: six pictures, three across and two down
local PICTURE = { x = -1560, z = -1560, w = 4600, h = 3040, cols = 3, rows = 2, tiles = { 109324719542228, 92220036276549, 101329499281509, 124530903054722, 94551921599522, 108200418028305 } }
Gps.picture = PICTURE
-- Fills a frame with the whole county
function Gps.paint(parent: GuiObject)
	for i, id in PICTURE.tiles do
		local c, r = (i - 1) % PICTURE.cols, math.floor((i - 1) / PICTURE.cols)
		local l = Instance.new("ImageLabel")
		l.Image = "rbxassetid://" .. id
		l.BackgroundTransparency = 1
		l.BorderSizePixel = 0
		l.ScaleType = Enum.ScaleType.Stretch
		l.Position = UDim2.fromScale(c / PICTURE.cols, r / PICTURE.rows)
		l.Size = UDim2.new(1 / PICTURE.cols, 1, 1 / PICTURE.rows, 1) -- one pixel over the edge, so no gap shows
		l.ZIndex = parent.ZIndex
		l.Parent = parent
	end
end

local kindIcon = { runner = "Cuffs", fire = "Hot", medical = "Medic", tow = "Truck", repair = "Signal", supply = "Parcel", alarm = "Atm", backup = "Backup", lost = "Kit" }
function Gps.icon(kind: string): string
	return kindIcon[kind] or "Alert"
end

-- ------------------------------------------------------------- goals

local jobIcon = { mission = "Missions", hot = "Hot", courier = "Parcel", supply = "Parcel", tow = "Truck", medic = "Medic" }
local function firstCar()
	for _, e in State.hot do
		if e.only == me.UserId and e.state == "listed" then
			return e
		end
	end
	return nil
end

-- What to do next with a car that belongs into a box
local function hint(b: any): string
	local pos = State.position()
	local p = pos and Bays.seen(b, pos)
	if not p or p.Magnitude > 230 then
		return b.name
	elseif me:GetAttribute("DropBlocked") then
		return "Not while the cops are this close!"
	elseif b.gate and p.Z > b.gate.far - 4 or math.abs(p.X) > 60 then
		return b.gate and "Drive in through the lit gate" or "Drive up to the glowing box"
	end
	return "Stop in the glowing box"
end

-- What the player should do now: { title, detail, pos, color, ends, pay, bay }
function Gps.goal(): any
	if State.opening then
		return State.opening
	end
	if Gps.race then
		local r = Gps.race
		return { title = r.race.name, detail = "Checkpoint " .. r.i .. " of " .. #r.race.points, pos = r.race.points[r.i], color = C.amber, race = true, icon = "Race" }
	end
	local job = State.job
	if job and (job.x or not State.waypoint) then -- a job without a place leaves room for your own marker
		local b = job.x and Bays.near(job.x, job.z)
		return { title = job.title, detail = b and hint(b) or job.place, pos = b and b.at.Position or job.x and V3(job.x, job.y or 0, job.z) or nil, color = C.good, ends = job.ends, pay = job.pay, icon = jobIcon[job.kind] or "Jobs", bay = b }
	end
	local team = State.team()
	local pos = State.position()
	if State.waypoint then
		return { title = "Your marker", detail = Roads.area(State.waypoint), pos = State.waypoint, color = C.blue, icon = "Map" }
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
			return { title = best.title, detail = best.detail, pos = V3(best.x, best.y or 0, best.z), color = C.amber, pay = best.pay, call = best, radius = best.radius, icon = Gps.icon(best.kind) }
		end
		return { title = "On duty", detail = "Waiting for the next call", icon = "Dispatch" }
	end
	local d = State.data
	if d.tut == 1 then
		local e = firstCar()
		if e then
			return { title = "Boost the " .. Cars.get(e.car).name, detail = "It's parked in Old Town. Pull up next to it.", pos = V3(e.x, e.y, e.z), color = C.orange, pay = e.pay, icon = "Hot" }
		end
	elseif d.tut == 3 then
		local n = me:GetAttribute("Garage")
		if n then
			return { title = "Check out your garage", detail = "Garage Row, number " .. n .. ". Cars on show earn rent.", pos = (Map.garage(n) * CFrame.new(0, 0, -14)).Position, color = C.amber, icon = "Home" }
		end
	elseif d.tut == 4 then
		local cost = Cars.get("Kitsune").price
		if (d.cash or 0) >= cost then
			return { title = "Buy your second car", detail = "The Kitsune is waiting at County Auto Mall.", pos = V3(-157, 0, 350), color = C.cyan, icon = "Key" }
		end
		return { title = "Earn " .. Util.short(cost - (d.cash or 0)) .. " more", detail = "Boost anything on the Hot List for the Kitsune.", icon = "Hot" }
	end
	-- nothing else to do: the next ring of the event
	local e = Gps.event
	if e and pos then
		local best, bd = nil, math.huge
		for _, q in e.points do
			local far = Util.dist2(q, pos)
			if far < bd then
				best, bd = q, far
			end
		end
		if best then
			return { title = e.name, detail = e.text, pos = best, color = C.pink, icon = "Star" }
		end
	end
	return nil
end

-- ------------------------------------------------------------- blips

-- Everything worth showing on a map: { pos, icon, color, name, edge }
function Gps.blips(): { any }
	local out = {}
	local function add(pos, icon, color, name, edge, size, radius)
		table.insert(out, { pos = pos, icon = icon, color = color, name = name, edge = edge, size = size, radius = radius })
	end
	local team = State.team()
	local heat = State.heat()
	if team == "Street" then
		for _, e in State.hot do
			if e.state == "listed" and (not e.only or e.only == me.UserId) then
				add(V3(e.x, e.y, e.z), tostring(e.tier), Config.Classes[Cars.get(e.car).class].color, "Tier " .. e.tier .. ": " .. Cars.get(e.car).full .. ", " .. Util.short(e.pay), false, 22)
			end
		end
		add(V3(14, 0, -40), "Target", rgb(92, 40, 52), "The Loadout")
		for _, s in Spots.atm do
			add(V3(s[1], s[2], s[3]), "Atm", rgb(24, 70, 92), s[6], false, 17)
		end
		if heat > 0 then
			for _, r in Map.Resprays do
				add(V3(r.x, r.y, r.z), "LayLow", rgb(120, 30, 92), r.name, true)
			end
		end
	else
		for _, c in State.calls do
			if c.state == "open" then
				add(V3(c.x, c.y, c.z), Gps.icon(c.kind), C.amber, c.title, true, 24, c.radius)
			end
		end
	end
	local n = me:GetAttribute("Garage")
	if n then
		add(Map.garage(n).Position, "Home", C.sign, "Your garage", true)
	end
	for _, q in { { "AutoMall", "Key" }, { "Gallery", "Key" }, { "Atelier", "Key" }, { "Tuner", "Mechanic" }, { "PoliceHQ", "Teams" }, { "Hospital", "Medic" }, { "Clinic", "Medic" } } do
		local p = Map.Places[q[1]]
		add(V3(p.x, 0, p.z), q[2], rgb(54, 62, 92), p.name)
	end
	add(V3(-880, 0, 120), "Engine", rgb(54, 62, 92), "Rescue 18")
	add(V3(-400, 0, 920), "Truck", rgb(54, 62, 92), "County Works yard")
	for _, r in Races.list do
		add(V3(r.x, r.y, r.z), "Race", rgb(54, 62, 92), r.name)
	end
	for _, j in Jumps.list do
		if not (State.data.jumps and State.data.jumps[j.id]) then
			add(V3(j.x, j.y, j.z), "Star", rgb(110, 62, 16), "Stunt jump", false, 16)
		end
	end
	local next_ = team == "Street" and not me:GetAttribute("Mission") and (State.data.tut or 0) >= 5 and Story.next(State.data.story)
	if next_ then
		add(next_.pos, "Missions", rgb(140, 96, 12), "Mission: " .. next_.name, true, 24)
	end
	if Gps.event then
		for _, q in Gps.event.points do
			add(q, "", C.pink, Gps.event.name, true, 18, Gps.event.radius)
		end
	end
	if Gps.crate then
		add(Gps.crate.pos, "Parcel", rgb(150, 96, 40), "Crate drop", true, 24)
	end
	for _, p in Players:GetPlayers() do
		if p ~= me then
			local root = p.Character and p.Character.PrimaryPart
			if root then
				local h = p:GetAttribute("Heat") or 0
				local pt = p:GetAttribute("Team")
				if team == "Police" and h > 0 then
					add(root.Position, "Cuffs", C.red, p.DisplayName .. ", " .. h .. " stars", true, 22)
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
		local on = workspace:FindFirstChild("Officers")
		for _, m in on and on:GetChildren() or {} do
			if m.PrimaryPart and not m:GetAttribute("Limp") then
				add(m.PrimaryPart.Position, "", blink and C.red or C.blue, "Officer", false, 9)
			end
		end
	end
	if me:GetAttribute("Mission") then
		local npc = workspace:FindFirstChild("Npc")
		for _, m in npc and npc:GetChildren() or {} do
			if m:GetAttribute("Role") == "hunter" and m.PrimaryPart and not m:GetAttribute("Wrecked") then
				add(m.PrimaryPart.Position, "", rgb(20, 20, 24), "Rival crew", true, 14)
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

-- ------------------------------------------- the way out, and the way in

-- Roads know nothing about walls. When something solid stands between a car and the road, the real way around it is
-- looked up: through the gate, out of the garage door, round the corner of the building.
local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true
local function blocked(a: Vector3, b: Vector3): boolean
	solid.FilterDescendantsInstances = { workspace.Map }
	local from, to = a + V3(0, 2.4, 0), b + V3(0, 2.4, 0)
	local hit = workspace:Raycast(from, to - from, solid)
	return hit ~= nil and hit.Normal.Y < 0.5
end
Gps.blocked = blocked

local finder = PathfindingService:CreatePath({ AgentRadius = 4.4, AgentHeight = 6, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 9 })
local function walkway(a: Vector3, b: Vector3): ({ Vector3 }?, number)
	local ok = pcall(finder.ComputeAsync, finder, a, b)
	if not ok or finder.Status ~= Enum.PathStatus.Success then
		return nil, math.huge
	end
	local pts, len = {}, 0
	for i, w in finder:GetWaypoints() do
		pts[i] = w.Position
		if i > 1 then
			len += (pts[i] - pts[i - 1]).Magnitude
		end
	end
	return pts, len
end

-- The closest points of up to four different roads
local function roadsNear(pos: Vector3, reach: number): { Vector3 }
	local list = {}
	for i, e in Roads.edges do
		if e.data.kind ~= "runway" then
			local best, bd = nil, reach
			for _, p in e.pts do
				local d = Util.dist2(p, pos)
				if d < bd and math.abs(p.Y - pos.Y) < 30 then
					best, bd = p, d
				end
			end
			if best then
				table.insert(list, { best, bd })
			end
		end
	end
	table.sort(list, function(x, y)
		return x[2] < y[2]
	end)
	local out = {}
	for i = 1, math.min(4, #list) do
		out[i] = list[i][1]
	end
	return out
end

-- Links between places and the road that were looked up: { at, road, way from at to road }
local links: { any } = {}
local looking = false
local function linkFor(at: Vector3): any
	for _, l in links do
		if (l.at - at).Magnitude < 6 then
			return l
		end
		-- still on the way out: keep to the same line
		if l.way then
			for i, p in l.way do
				if (p - at).Magnitude < 9 then
					return { at = at, road = l.road, way = table.move(l.way, i, #l.way, 1, {}) }
				end
			end
		end
	end
	return nil
end
local function lookUp(at: Vector3)
	if looking then
		return
	end
	looking = true
	task.spawn(function()
		local best, bl, road = nil, math.huge, nil
		for _, r in roadsNear(at, 230) do
			local w, len = walkway(at, r)
			if w and len < bl then
				best, bl, road = w, len, r
			end
		end
		table.insert(links, 1, { at = at, road = road, way = best })
		if #links > 24 then
			table.remove(links)
		end
		looking = false
	end)
end

-- A place's link to the road, or nothing when the straight line is free (or while it is still being looked up)
local function link(at: Vector3, other: Vector3, first: Vector3): any
	local l = linkFor(at)
	if l then
		return l.way and l or nil
	end
	if blocked(at, first) then
		lookUp(at)
	end
	return nil
end

local function plan(pos: Vector3, goal: Vector3): { Vector3 }
	local pts = Roads.route(pos, goal)
	if #pts < 2 then
		return pts
	end
	local out = link(pos, goal, (pts[1] - pos).Magnitude > 2 and pts[1] or pts[2])
	local into = nil
	if (goal - pos).Magnitude < 420 then
		local n = #pts
		into = link(goal, pos, (pts[n] - goal).Magnitude > 2 and pts[n] or pts[n - 1])
	end
	if not out and not into then
		return pts
	end
	local list = {}
	if out then
		for _, p in out.way do
			table.insert(list, p)
		end
	end
	for _, p in Roads.route(out and out.road or pos, into and into.road or goal) do
		table.insert(list, p)
	end
	if into then
		for i = #into.way, 1, -1 do
			table.insert(list, into.way[i])
		end
	end
	return list
end

-- To a box: line up in front of the gate, go through the middle of it, and straight on
local function into(pos: Vector3, b: any): { Vector3 }
	local seen, far = Bays.seen(b, pos), b.gate and b.gate.far or Bays.size.Z / 2
	local list
	if Bays.indoors(b, pos) or seen.Z < far + 30 and seen.Z > -Bays.size.Z / 2 and math.abs(seen.X) < 26 then
		list = { pos }
	else
		list = plan(pos, Bays.front(b))
		table.insert(list, Bays.front(b))
	end
	if b.gate and seen.Z > far + 4 then
		table.insert(list, (b.at * CFrame.new(0, 0, far)).Position)
	end
	table.insert(list, b.at.Position)
	return list
end

local goalNow: any = nil
local routeAt = 0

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
		Gps.route = g.bay and into(pos, g.bay) or plan(pos, g.pos)
	end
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
	-- fades away when you are there, so it does not colour everything around you
	local close = on and not g.race and math.clamp(((g.pos - pos).Magnitude - (g.bay and 120 or 16)) / 34, 0, 1) or 1
	beacon.Transparency = on and 1 - 0.28 * close or 1
	ring.Transparency = on and not g.bay and 1 - 0.45 * math.max(close, 0.25) or 1 -- a box is drawn by Parking
	tag.Enabled = on and not (g.bay and close < 0.5)
	if on then
		local d = (g.pos - pos).Magnitude
		local wide = math.clamp(d / 60, 1.4, 14)
		beacon.Size = V3(500, wide, wide)
		beacon.CFrame = CFrame.new(g.pos + V3(0, 250, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beacon.Color = g.color
		local r = (g.race and Gps.race.race.radius * 1.1 or g.radius and g.radius * 2 or 26) * (1 + math.sin(os.clock() * 3) * 0.04)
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
	tag = Ui.new("BillboardGui", { Name = "GoalTag", Adornee = at, Size = UDim2.fromOffset(140, 36), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, ResetOnSpawn = false, Parent = me.PlayerGui })
	Ui.label("", 20, { Name = "Text", FontFace = Ui.title, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = tag })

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
