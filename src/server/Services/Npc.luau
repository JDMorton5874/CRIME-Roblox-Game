--[[
	Npc: every car without a person in it. Traffic, police cruisers and the runners that police players chase.
	The server steers them along the road network as real physics bodies, so clients see smooth movement
	and players can bump into them.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Chassis = require(Shared.Chassis)
local Config = require(Shared.Config)
local Impact = require(Shared.Impact)
local Map = require(Shared.MapData)
local Path = require(Shared.Path)
local Roads = require(Shared.Roads)
local Teams = require(Shared.Teams)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Cops = require(script.Parent.Cops)
local Late = require(script.Parent.Late)
local Pilot = require(script.Parent.Pilot)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local MPH = Config.MPH
local Npc = {}

local folder = workspace:FindFirstChild("Npc") or Instance.new("Folder")
folder.Name = "Npc"
folder.Parent = workspace
-- forces live in a camera folder: what is in there never goes to the players' devices
local holder = Instance.new("Camera")
holder.Name = "Forces"
holder.Parent = workspace

local units: { any } = {}
local byModel: { [Model]: any } = {}
local wantCops: { [Player]: { n: number, stars: number } } = {}
local rng = Random.new()
Npc.units = units

local TRAFFIC_MAX = 11
local COPS_MAX = 6
local trafficIds = { "Pocket", "Regent", "Grit", "Kitsune", "Takt", "Warden", "Parcel", "Parcel", "Regent", "Slab" }
local copCars = { "Regent", "Regent", "Takt", "Warden", "Vandal" }
local limitShare = { highway = 0.72, avenue = 0.78, street = 0.8, mountain = 0.7, desert = 0.75, runway = 0.5 }

-- ------------------------------------------------------------- lanes

local function plainNode(id)
	local list = Map.EdgesAt[id]
	return #list == 2 and list[1].kind == list[2].kind and list[1].name == list[2].name
end
local trim = {}
for id, list in Map.EdgesAt do
	local w = 0
	for _, e in list do
		w = math.max(w, Map.RoadTypes[e.kind].width / 2)
	end
	trim[id] = plainNode(id) and 0 or w + 5
end
local function signalAt(id)
	local i, j = id:match("^C(%d)(%d)$")
	return i ~= nil and (i == "3" or i == "4" or j == "3")
end

local laneCache = {}
-- Points of one lane in driving order: { p = position, stop = signal axis on the last one }
local function lanePoints(e: number, forward: boolean, lane: number)
	local key = e * 100 + lane * 10 + (forward and 1 or 0)
	if laneCache[key] then
		return laneCache[key]
	end
	local edge = Roads.edges[e]
	local d = edge.data
	local offset = Roads.lane(d.kind, lane)
	local out = {}
	local n = #edge.pts
	local ta, tb = math.min(trim[d.a], edge.length * 0.4), math.min(trim[d.b], edge.length * 0.4)
	for i = 1, n do
		local k = forward and i or n + 1 - i
		if edge.at[k] >= ta and edge.at[k] <= edge.length - tb then
			local a, b = edge.pts[math.max(k - 1, 1)], edge.pts[math.min(k + 1, n)]
			local dir = (b - a).Unit * (forward and 1 or -1)
			table.insert(out, { p = edge.pts[k] + dir:Cross(UP).Unit * offset })
		end
	end
	local ends = forward and d.b or d.a
	if #out > 1 and signalAt(ends) then
		local v = out[#out].p - out[#out - 1].p
		out[#out].stop = math.abs(v.Z) > math.abs(v.X) and "NS" or "EW"
	end
	laneCache[key] = out
	return out
end

local function endNode(e, forward)
	local d = Roads.edges[e].data
	return forward and d.b or d.a
end

-- Adds the next road to a unit's plan
local function extend(u)
	local node = endNode(u.edge, u.forward)
	local options, total = {}, 0
	local here = Roads.edges[u.edge]
	local n = #here.pts
	local heading = u.forward and (here.pts[n] - here.pts[n - 1]) or (here.pts[1] - here.pts[2])
	for _, e in Map.EdgesAt[node] do
		if e.index ~= u.edge and (e.kind ~= "runway" or u.kind == "runner") then
			local pts = Roads.edges[e.index].pts
			local fwd = e.a == node
			local dir = fwd and (pts[2] - pts[1]) or (pts[#pts - 1] - pts[#pts])
			local c = heading.Unit:Dot(dir.Unit)
			local w = c > 0.7 and 3 or c > -0.4 and 1 or 0.05
			if u.flee then
				-- run away from whoever is close
				local far = pts[fwd and #pts or 1]
				w *= math.clamp((far - u.flee).Magnitude / 200, 0.1, 4) ^ 2
			end
			total += w
			table.insert(options, { e.index, fwd, w })
		end
	end
	if #options == 0 then
		u.forward = not u.forward
	else
		local r = rng:NextNumber() * total
		for _, o in options do
			r -= o[3]
			if r <= 0 then
				u.edge, u.forward = o[1], o[2]
				break
			end
		end
	end
	local kind = Roads.edges[u.edge].data.kind
	local lanes = Map.RoadTypes[kind].lanes
	u.lane = math.clamp(u.lane + rng:NextInteger(-1, 1), 1, lanes)
	for _, q in lanePoints(u.edge, u.forward, u.lane) do
		table.insert(u.queue, q)
	end
end

-- ------------------------------------------------------------ bodies

local function build(id: string, cf: CFrame, o: any)
	local model = ReplicatedStorage.Assets.Cars[id]:Clone()
	local root = model.PrimaryPart :: BasePart
	model.DriverSeat:Destroy()
	model.PassengerSeat:Destroy()
	Cars.paint(model, id, o.look)
	if o.livery and model.Visual:FindFirstChild("Livery") then
		model.Visual.Livery.Transparency = 0
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			-- the two boxes it bumps into things with are as solid as a player's car: walls, trees and other cars count
			p.CollisionGroup = p.CanCollide and "Cars" or "Npc"
		end
	end
	root.CanQuery = true
	local pp = root.CustomPhysicalProperties
	if pp then
		-- a little lighter than the same car with a player in it, so you keep the better part of your speed
		root.CustomPhysicalProperties = PhysicalProperties.new(pp.Density * 0.72, pp.Friction, pp.Elasticity, pp.FrictionWeight, pp.ElasticityWeight)
	end
	model:SetAttribute("CarId", id)
	model:SetAttribute("Kind", "npc")
	model:SetAttribute("Role", o.role)
	model:SetAttribute("Engine", Cars.get(id).engine)
	model:SetAttribute("Top", 200)
	model:SetAttribute("Hp", 100)
	model:PivotTo(cf * CFrame.new(0, model:GetAttribute("RootY"), 0))
	if o.bar then
		Vehicles.lightBar(model, o.bar)
	end
	Chassis.prepare(root)
	CollectionService:AddTag(model, "Car")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local u = {
		model = model, root = root, rootY = model:GetAttribute("RootY") + Config.Feel.Ride, kind = o.role, queue = {}, speed = 0, hp = 100, lane = 1, edge = 1, forward = true,
		born = os.clock(), stuck = 0, pos = root.Position, dir = Util.flat(cf.LookVector).Unit, way = Util.flat(cf.LookVector).Unit, body = Chassis.new(model, holder, o.role), k = 0, go = 0, pull = 20, limp = 0,
	}
	table.insert(units, u)
	byModel[model] = u
	return u
end

function Npc.remove(u)
	local i = table.find(units, u)
	if i then
		table.remove(units, i)
	end
	byModel[u.model] = nil
	u.dead = true
	Chassis.free(u.body)
	u.model:Destroy()
end
function Npc.unit(model: Model)
	return byModel[model]
end

local function playerSpots(): { Vector3 }
	local t = {}
	for _, p in Players:GetPlayers() do
		local pos = Vehicles.position(p)
		if pos then
			table.insert(t, pos)
		end
	end
	return t
end

local function nearestTo(pos, list): number
	local d = math.huge
	for _, q in list do
		d = math.min(d, Util.dist2(pos, q))
	end
	return d
end

-- A road point at roughly this distance from pos: edge index, point index
local function roadSpot(pos: Vector3, lo: number, hi: number, away: { Vector3 }, minAway: number, toward: Vector3?)
	for _ = 1, 14 do
		local a = rng:NextNumber() * math.pi * 2
		if toward and toward.Magnitude > 8 then
			a = math.atan2(toward.Z, toward.X) + rng:NextNumber(-1.1, 1.1)
		end
		local r = rng:NextNumber(lo, hi)
		local e, k = Roads.nearest(pos + V3(math.cos(a) * r, 0, math.sin(a) * r), 260)
		if e and k then
			local p = Roads.edges[e].pts[k]
			local d = Util.dist2(p, pos)
			if d > lo * 0.8 and d < hi * 1.25 and nearestTo(p, away) > minAway then
				local clear = true
				for _, u in units do
					if Util.dist2(u.root.Position, p) < 34 then
						clear = false
						break
					end
				end
				if clear then
					return e, k
				end
			end
		end
	end
	return nil
end

-- Puts a unit on a lane and gives it the rest of that road as its plan
local function startOnRoad(id, e, k, forward, o)
	local kind = Roads.edges[e].data.kind
	local lane = rng:NextInteger(1, Map.RoadTypes[kind].lanes)
	local list = lanePoints(e, forward, lane)
	if #list < 3 then
		return nil
	end
	local at = Roads.edges[e].pts[k]
	local best, bd = 1, math.huge
	for i, q in list do
		local d = Util.dist2(q.p, at)
		if d < bd then
			best, bd = i, d
		end
	end
	best = math.min(best, #list - 1)
	local cf = CFrame.lookAt(list[best].p, list[best + 1].p)
	local u = build(id, cf, o)
	u.edge, u.forward, u.lane = e, forward, lane
	for i = best + 1, #list do
		table.insert(u.queue, list[i])
	end
	return u
end

-- ---------------------------------------------------------- steering

local function ahead(u, from: Vector3, dist: number): Vector3
	local left, last = dist, from
	for _, q in u.queue do
		local d = Util.dist2(q.p, last)
		if d >= left then
			return last:Lerp(q.p, left / math.max(d, 0.01))
		end
		left -= d
		last = q.p
	end
	return last
end

local function follow(u, pos)
	-- forget points that are behind us
	local reach = 9 + u.speed * 0.1
	while #u.queue > 1 do
		local q = u.queue[1].p
		local to = Util.flat(q - pos)
		if to.Magnitude < reach or to:Dot(u.dir) < -2 and to.Magnitude < 60 then
			table.remove(u.queue, 1)
		else
			break
		end
	end
end

local carParams = Vehicles.groundParams

-- What the driver wants. The car itself does the rest (see Chassis)
local function command(u, k: number, go: number, pull: number)
	u.k, u.go, u.pull = k, go, pull
	if u.owner then
		local c = V3(math.round(k * 10000) / 10000, math.round(go), pull)
		if c ~= u.said then
			u.said = c
			u.model:SetAttribute("Cmd", c)
		end
	end
end

-- After a crash nobody drives for a moment. Returns true while that lasts
local function shocked(u): boolean
	if os.clock() < u.limp or u.hp <= 0 then
		command(u, 0, 0, 0)
		return true
	end
	return false
end

-- something hit it: change is how its speed changed
local function clash(u, change: Vector3, dent: string?, by: Player?)
	local hard = change.Magnitude
	if hard < 8 then
		return
	end
	local now = os.clock()
	local rest = u.target and math.clamp(hard / 75, 0.35, 1.1) or math.clamp(hard / 38, 0.8, 2.6)
	u.limp, u.spin = math.max(u.limp, now + rest), nil
	u.model:SetAttribute("Limp", workspace:GetServerTimeNow() + rest)
	u.back, u.jam, u.thinkAt = 0, 0, 0
	if u.kind == "traffic" then
		-- some get out of there as fast as they can, the others stand around and lean on the horn
		u.pace = rng:NextNumber() < 0.4 and 1.7 or u.pace
		u.calm = now + 9
		if hard > 14 then
			u.honk = now + rest + rng:NextNumber(0.6, 1.8)
		end
	end
	if hard > 24 and now > (u.hurtAt or 0) then
		u.hurtAt = now + 0.4
		Npc.hurt(u.model, Impact.damage(hard, Impact.CAR, "side") * (u.kind == "traffic" and 1.4 or 1))
	end
	if dent then
		Vehicles.dent(u.model, dent)
	end
	-- everybody close by sees and hears it, except the one whose device already showed it
	if hard > 20 then
		local at = u.root.Position - change.Unit * 6
		for _, p in Players:GetPlayers() do
			local pos = p ~= by and Vehicles.position(p)
			if pos and (pos - at).Magnitude < 380 then
				Net.send(p, "Crash", u.model, at, math.min(hard * 1.3, 150))
			end
		end
	end
end

local goesFirst = Pilot.first

-- backs up for a moment, with its nose swinging to where it wants to go. False if something is behind it
local function backUp(u, goal: Vector3, time: number): boolean
	if not Pilot.behind(u) then
		return false
	end
	u.back = time
	u.backTurn = u.dir:Cross(Util.flat(goal - u.pos)).Y >= 0 and 1 or -1
	return true
end

-- Drives towards a point with open eyes (see Pilot): around what is in the way, and backs out where it is stuck
local function steer(u, goal: Vector3, want: number, dt: number, accel: number, o: any?)
	u.goal = goal
	if shocked(u) then
		return
	end
	if (u.back or 0) > 0 then
		u.back -= dt
		if u.back <= 0 or not Pilot.behind(u) then
			u.back, u.thinkAt = 0, 0
			command(u, 0, 0, accel)
		else
			-- the wheels point the other way, so the nose swings to where it wants to go
			command(u, -u.backTurn / Pilot.Radius, -20, accel)
		end
		return
	end
	if u.spin then
		-- in the middle of a handbrake turn: until the nose points the right way or the car has stopped
		local to = Util.flat(goal - u.pos)
		local there = to.Magnitude < 1 or to.Unit:Dot(u.dir) > 0.55
		if there or os.clock() > u.spin or u.root.AssemblyLinearVelocity.Magnitude < 7 then
			u.spin, u.thinkAt, u.turning = nil, 0, nil
		else
			command(u, u.spinSide / Pilot.Radius, 0, -1)
			return
		end
	end
	local k, safe = Pilot.think(u, goal, want, o)
	-- wants to go and cannot: backs up and turns its nose to where it wants to be
	u.jam = want > 9 and math.abs(u.speed) < 5 and (u.jam or 0) + dt or 0
	local other = u.blocked and u.by and byModel[u.by]
	if other and math.abs(other.speed) < 6 and u.jam > 0 then
		-- Nose to nose with another driver. The one without the right of way makes room at once, or if he can't because
		-- something is behind him, the other one does
		local waits = goesFirst(u, other) and (other.back or 0) <= 0
		if u.jam > (waits and 1.1 or 0.25) and (other.back or 0) <= 0 and backUp(u, goal, 1.1) then
			u.jam = 0
		end
	elseif u.jam > 0.9 then -- in that time every car gets going, so this one is stuck on something
		u.jam = 0
		backUp(u, goal, 1.3)
	end
	command(u, k, safe, accel)
end

-- Follows the lane it is in. For traffic on an empty road, that needs no eyes
local function drive(u, look: Vector3, want: number, accel: number)
	if shocked(u) then
		return
	end
	local to = Util.flat(look - u.pos)
	local k = 0
	if to.Magnitude > 1.5 then
		local angle = math.atan2(u.dir:Cross(to).Y, u.dir:Dot(to))
		local most = math.min(1 / Pilot.Radius, Pilot.Grip / math.max(u.speed * u.speed, 1))
		k = math.clamp(2 * math.sin(math.clamp(angle, -1.5, 1.5)) / math.max(to.Magnitude, 8), -most, most)
		if math.abs(angle) > 0.5 and want > 14 then
			want = math.max(14, want * math.clamp(1.3 - math.abs(angle) * 0.7, 0.16, 1))
		end
	end
	command(u, k, want, accel)
end

-- How fast the road ahead allows, given how much it bends
local function bendSpeed(u, pos, top)
	local a = ahead(u, pos, 20 + u.speed * 0.35)
	local b = ahead(u, pos, 44 + u.speed * 0.8)
	local v1, v2 = Util.flat(a - pos), Util.flat(b - a)
	if v1.Magnitude < 1 or v2.Magnitude < 1 then
		return top
	end
	local c = math.clamp(v1.Unit:Dot(v2.Unit), -1, 1)
	local bend = math.acos(c)
	return math.min(top, math.max(30, 400 / (1 + bend * 6)))
end

local function trafficStep(u, dt, now)
	local pos = u.pos
	follow(u, pos)
	if #u.queue < 9 then
		extend(u)
	end
	if u.calm and os.clock() > u.calm then
		u.calm, u.pace = nil, u.usual
	end
	local kind = Roads.edges[u.edge].data.kind
	local top = Map.RoadTypes[kind].limit * MPH * limitShare[kind] * (u.pace or 1)
	local want = bendSpeed(u, pos, top)
	-- A siren that gets here soon. Whoever is still in front of the intersection stops there, whoever is in it gets out of it,
	-- everybody else pulls over to the right
	for _, o in units do
		if o.kind == "cop" and o.target and math.abs(o.pos.Y - pos.Y) < 14 and Util.dist2(o.pos, pos) < 60 + o.speed * 1.3 then
			u.yield = os.clock() + 1.4
			break
		end
	end
	local siren = os.clock() < (u.yield or 0)
	-- red lights
	local walked, last = 0, pos
	for i, q in u.queue do
		walked += Util.dist2(q.p, last)
		last = q.p
		if q.stop then
			if walked < 14 + u.speed * u.speed / 110 and walked > 5 and (siren or Util.signal(q.stop, now) ~= "green") then
				want = math.min(want, math.max(0, (walked - 9) * 1.4))
				u.waiting = true
			end
			break
		end
		if i > 9 then
			break
		end
	end
	-- cars in front
	u.front = nil
	do
		local range = 18 + u.speed * 0.75
		local function check(p: Vector3): boolean
			local rel = p - pos
			local f = rel:Dot(u.dir)
			if f > 1 and f < range and (rel - u.dir * f).Magnitude < 7 then
				want = math.min(want, math.max(0, (f - 24) * 1.3))
				return f < 28
			end
			return false
		end
		-- a person's car gets much more room: where it is now, and where it will be in a moment
		local function giveWay(m)
			local v = Util.flat(m.PrimaryPart.AssemblyLinearVelocity)
			local at = Late.pose(m.PrimaryPart, Late.of(Vehicles.driver(m)))
			for _, t in { 0, 0.5, 1 } do
				local rel = at + v * t - (pos + u.dir * u.speed * t)
				local f = rel:Dot(u.dir)
				if f > -4 and f < range + 14 and (rel - u.dir * f).Magnitude < 11 and math.abs(rel.Y) < 12 then
					want = math.min(want, math.max(0, (f - 27) * 1.1))
				end
			end
		end
		for _, o in units do
			if o ~= u and check(o.pos) then
				u.front = o
			end
		end
		for _, m in Vehicles.folder:GetChildren() do
			if m:IsA("Model") and m.PrimaryPart then
				if m:GetAttribute("Driver") then
					giveWay(m)
				else
					check(m.PrimaryPart.Position)
				end
			end
		end
	end
	if u.speed < 3 and not u.waiting then
		u.stuck += dt
		if u.front and u.front.front == u and u.stuck > 0.5 and goesFirst(u, u.front) then
			u.pass = os.clock() + 3 -- both wait for each other: this one drives around the other
			u.front.stuck = 0
		elseif u.stuck > 1.6 then
			u.pass = os.clock() + 5 -- somebody is standing there: drives around
		end
		if u.stuck > 9 then
			-- never pushes through: it turns off and somebody else drives by later
			u.stuck = 0
			u.gone = os.clock()
		end
	else
		u.stuck = 0
	end
	u.waiting = false
	-- somebody comes at it much too fast, from behind or head-on: out of the way, and tells him what it thinks of that
	for _, m in Vehicles.folder:GetChildren() do
		local r = m:IsA("Model") and m:GetAttribute("Driver") and m.PrimaryPart
		if r then
			local rel = Util.flat(pos - r.Position)
			local d = rel.Magnitude
			local v = Util.flat(r.AssemblyLinearVelocity)
			if d < 130 and d > 6 and v.Magnitude > 45 and math.abs(r.Position.Y - pos.Y) < 12 then
				local closing = (v - u.dir * u.speed):Dot(rel / d)
				local beside = (rel - v.Unit * rel:Dot(v.Unit)).Magnitude
				if closing > 34 and beside < 9 and d / closing < 1.5 then
					u.yield = os.clock() + 1.1
					if not u.honk and rng:NextNumber() < 0.25 then
						u.honk = os.clock()
					end
				end
			end
		end
	end
	if os.clock() < (u.yield or 0) and not Roads.atNode(pos, 30) then
		local to = ahead(u, pos, 16 + u.speed * 0.3)
		local way = Util.flat(to - pos)
		if way.Magnitude > 1 then
			to += way.Unit:Cross(UP) * 4.5
		end
		steer(u, to, math.min(want, 15), dt, 16, { road = true })
	elseif os.clock() < (u.pass or 0) then
		steer(u, ahead(u, pos, 34), math.min(top, 30), dt, 16, { road = true })
	else
		drive(u, ahead(u, pos, 13 + u.speed * 0.26), want, 20)
	end
end

-- ------------------------------------------------------------ police

local function clearView(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, carParams) == nil
end
Npc.clearView = clearView

-- Nothing to do: back on the nearest road and away with the traffic
local function patrol(u, dt, now)
	if not u.home then
		u.home = true
		u.queue = {}
		local e, k = Roads.nearest(u.root.Position, 400)
		if e and k then
			local pts = Roads.edges[e].pts
			local way = pts[math.min(k + 1, #pts)] - pts[math.max(k - 1, 1)]
			u.edge, u.forward, u.lane = e, way:Dot(u.dir) >= 0, 1
			local list = lanePoints(e, u.forward, 1)
			for _, q in list do
				if Util.flat(q.p - u.pos):Dot(u.dir) > 6 then
					table.insert(u.queue, q)
				end
			end
		end
	end
	trafficStep(u, dt, now)
end

-- a road point somewhere around here
local function anySpot(pos: Vector3, lo: number, hi: number): Vector3?
	local e, k = roadSpot(pos, lo, hi, {}, 0)
	return e and Roads.edges[e].pts[k] or nil
end

-- Plans its way far enough ahead to brake in time, road by road
local function onwards(u, pos: Vector3): (Vector3, number)
	local t = u.path
	if not t or Path.left(t) < 230 then
		local raw = t and table.move(t.line, math.max(1, t.at - 5), t.n, 1, {}) or { pos }
		local before = #raw
		repeat
			local n = #u.queue
			for _, q in u.queue do
				table.insert(raw, q.p)
			end
			u.queue = {}
			extend(u)
		until #raw - before > 22 or #u.queue == 0 and n == 0
		t = Path.make(raw, { round = 20, grip = 84, brakes = 48 })
		u.path = t
	end
	local to, allowed = Path.follow(t, pos, u.speed, 9 + math.max(u.speed, 0) * 0.3)
	return Pilot.lane(u, t.p, t.s, t.at, t.n, to, allowed)
end

local function runnerStep(u, dt)
	local pos = u.pos
	local near, nd = nil, math.huge
	for _, p in Players:GetPlayers() do
		if p == u.chaser or not u.chaser and p:GetAttribute("Team") == "Police" then
			local q = Vehicles.position(p)
			if q and Util.dist2(q, pos) < nd then
				near, nd = q, Util.dist2(q, pos)
			end
		end
	end
	u.flee = nd < 260 and near or nil
	local top = (u.top or 100) * MPH * (0.45 + 0.55 * u.hp / 100)
	if u.chaser then
		-- a chase in a mission does not go on forever: the longer it takes, the more he slows down
		u.tired = math.min((u.tired or 0) + dt / 90, 0.38)
		top *= 1 - u.tired
	end
	-- flat out only while somebody is right behind. Further away it eases off, so a chase can always be caught up
	top *= Util.lerp(1, 0.52, math.clamp((nd - 110) / 230, 0, 1))
	local to, allowed = onwards(u, pos)
	steer(u, to, u.hp <= 0 and 0 or math.min(allowed, top), dt, 46, { road = true })
end

-- ----------------------------------------------------------- outside

function Npc.cops(player: Player, n: number, stars: number)
	if n <= 0 then
		wantCops[player] = nil
		Cops.forget(player)
	else
		wantCops[player] = { n = n, stars = stars }
	end
end

-- Cruisers right on the bumper, for the first minute of the game
function Npc.tail(player: Player, n: number)
	local m = Vehicles.of(player)
	local root = m and m.PrimaryPart
	if not root then
		return
	end
	local flat = CFrame.lookAt(root.Position, root.Position + Util.flat(root.CFrame.LookVector))
	for i = 1, n do
		local at = flat * CFrame.new(i % 2 == 0 and 9 or -7, 0, 44 + i * 20)
		local hit = workspace:Raycast(at.Position + V3(0, 14, 0), V3(0, -40, 0), carParams)
		if hit then
			local look = Teams.list.Police.look
			local u = build(copCars[2], at.Rotation + hit.Position, { role = "cop", look = { paint = look.paint, plate = "COUNTY" }, livery = true, bar = "police" })
			u.target, u.stars = player, 2
			u.root.AssemblyLinearVelocity = u.dir * 90
			u.model:SetAttribute("Siren", true)
			u.model:SetAttribute("Lights", true)
		end
	end
end

-- A rival crew. They do not arrest anybody, they want the car you are in, so they ram. After a hit they back off and line up
-- for the next one. Nobody keeps pushing, and whoever is boxed in gets a gap to drive through.
local function hunterStep(u, dt)
	local pos = u.pos
	if not u.target then
		steer(u, pos + u.dir * 40, 40, dt, 30) -- called off: rolls away
		return
	end
	local goal = u.target.Parent and Vehicles.soon(u.target)
	local dist = goal and Util.dist2(pos, goal) or math.huge
	if not goal or dist > 760 then
		Npc.remove(u)
		return
	end
	if shocked(u) then
		return
	end
	local model = Vehicles.of(u.target)
	local vel = model and model.PrimaryPart and Util.flat(model.PrimaryPart.AssemblyLinearVelocity) or Vector3.zero
	local now = os.clock()
	local direct = dist < 190 and math.abs(goal.Y - pos.Y) < 26 and clearView(pos + V3(0, 3, 0), goal + V3(0, 2.5, 0))
	u.press = dist < 19 and u.speed < 12 and vel.Magnitude < 14 and (u.press or 0) + dt or 0
	if u.press > 0.5 then
		u.press = 0
		u.rest = now + rng:NextNumber(4.6, 6.6)
		backUp(u, goal, 3) -- far enough for a real run-up
	end
	if now < (u.rest or 0) and vel.Magnitude < 20 then
		steer(u, goal, 0, dt, 30)
	elseif direct then
		-- swings out, then comes in from the side: one after the other, never all at once
		local beat = (now * 0.42 + u.slot * 0.5) % 1
		local side = vel.Magnitude > 20 and vel.Unit:Cross(UP) or Vector3.zero
		local attack = beat > 0.55
		local lead = goal + vel * math.clamp(dist / 220, 0.1, 0.5) + side * (attack and 0 or (u.slot % 2 == 0 and 19 or -19))
		local want = math.clamp(vel.Magnitude + (attack and 30 or (dist - 26) * 1.1), 26, u.top * MPH)
		u.path = nil
		steer(u, lead, want, dt, 48, { touch = attack and model or nil })
	else
		local t = Path.to(u, pos, goal, now)
		local to, allowed = Path.follow(t, pos, u.speed, 9 + math.max(u.speed, 0) * 0.3)
		to, allowed = Pilot.lane(u, t.p, t.s, t.at, t.n, to, math.min(allowed, u.top * MPH * 1.12))
		steer(u, to, allowed, dt, 44, { road = true })
	end
end

function Npc.hunters(player: Player, n: number, id: string, top: number): number
	local pos = Vehicles.position(player)
	local made = 0
	for i = 1, n do
		local e, k = roadSpot(pos or Vector3.zero, 170, 330, playerSpots(), 130)
		if pos and e then
			local pts = Roads.edges[e].pts
			local near = pts[math.min(k + 1, #pts)]
			local u = startOnRoad(id, e, k, Util.dist2(near, pos) < Util.dist2(pts[k], pos), { role = "hunter", look = { paint = Color3.fromRGB(20, 20, 24), finish = "Matte", plate = "NO LOVE" } })
			if u then
				u.target, u.slot, u.top, u.hp = player, i - 1, top, 90
				u.root.AssemblyLinearVelocity = u.dir * 50
				u.model:SetAttribute("Lights", true)
				made += 1
			end
		end
	end
	return made
end
function Npc.callOff(player: Player)
	for i = #units, 1, -1 do
		local u = units[i]
		if u.kind == "hunter" and u.target == player then
			u.gone = u.gone or os.clock() + 5
			u.target = nil
		end
	end
end

function Npc.copsNear(pos: Vector3, range: number): (number, any?)
	local n, first = 0, nil
	for _, u in units do
		if u.kind == "cop" and u.hp > 0 and Util.dist2(u.root.Position, pos) < range then
			n += 1
			first = first or u
		end
	end
	return n, first
end

function Npc.sees(player: Player): boolean
	for _, u in units do
		if u.kind == "cop" and u.hp > 0 and u.sees and u.target == player then
			return true
		end
	end
	return Npc.eyes ~= nil and Npc.eyes(player)
end
Npc.eyes = nil :: ((Player) -> boolean)? -- given by Officers: one of them sees this player
Npc.grip = nil :: ((Player) -> number)? -- and how many are close enough to grab him

Npc.onWreck = nil :: ((any, number) -> ())? -- given by Burn

-- one of the county's cars?
function Npc.ours(model: Model): boolean
	return byModel[model] ~= nil
end

function Npc.hurt(model: Model, amount: number): any?
	local u = byModel[model]
	if not u or u.hp <= 0 then
		return nil
	end
	u.hp = math.max(0, u.hp - amount * (1 - (Cars.get(model:GetAttribute("CarId")).armor or 0)))
	model:SetAttribute("Hp", u.hp)
	if u.hp <= 0 then
		model:SetAttribute("Wrecked", true)
		model:SetAttribute("Siren", nil)
		if u.kind ~= "runner" then
			u.gone = os.clock() + (u.kind == "traffic" and 24 or 12)
		end
		if Npc.onWreck then
			Npc.onWreck(u, amount)
		end
	end
	return u
end

function Npc.runner(id: string, near: Vector3, top: number, look: any?)
	local e, k = roadSpot(near, 260, 620, {}, 0)
	if not e then
		return nil
	end
	local u = startOnRoad(id, e, k, rng:NextNumber() < 0.5, { role = "runner", look = look })
	if u then
		u.top = top
		u.model:SetAttribute("Lights", true)
	end
	return u
end

local function manage()
	local spots = playerSpots()
	local traffic, cops = 0, 0
	local perTarget = {}
	for i = #units, 1, -1 do
		local u = units[i]
		local d = nearestTo(u.root.Position, spots)
		if u.gone and os.clock() > u.gone then
			Npc.remove(u)
		elseif u.root.Position.Y < -30 then
			Npc.remove(u)
		elseif u.kind == "traffic" then
			if d > 860 then
				Npc.remove(u)
			else
				traffic += 1
			end
		elseif u.kind == "cop" then
			local want = u.target and wantCops[u.target]
			if not want then
				if not u.leaving then
					u.leaving = os.clock()
					u.target = nil
					u.model:SetAttribute("Siren", nil)
				end
				if os.clock() - u.leaving > 25 or d > 260 then
					Npc.remove(u)
				end
			else
				u.stars = want.stars
				perTarget[u.target] = (perTarget[u.target] or 0) + (u.hp > 0 and 1 or 0)
				cops += u.hp > 0 and 1 or 0
			end
		end
	end
	if #spots == 0 then
		return
	end
	local goal = math.min(TRAFFIC_MAX, 6 + #spots * 3)
	if traffic < goal then
		local pos = spots[rng:NextInteger(1, #spots)]
		local e, k = roadSpot(pos, 230, 560, spots, 190)
		if e then
			local id = trafficIds[rng:NextInteger(1, #trafficIds)]
			local u = startOnRoad(id, e, k, rng:NextNumber() < 0.5, { role = "traffic", look = { paint = Cars.palette[rng:NextInteger(1, #Cars.palette)] } })
			if u then
				u.pace = rng:NextNumber(0.85, 1.1)
				u.usual = u.pace
			end
		end
	end
	for player, want in wantCops do
		local pos = player.Parent and Vehicles.position(player)
		if not pos then
			if not player.Parent then
				wantCops[player] = nil
			end
		elseif (perTarget[player] or 0) < want.n and cops < COPS_MAX then
			local m = Vehicles.with(player)
			local vel = m and m.PrimaryPart and m.PrimaryPart.AssemblyLinearVelocity or Vector3.zero
			-- Most of them come up from behind, at your speed. Every third one is waiting further down the road
			local n = player:GetAttribute("CopCount") or 0
			local front = n % 3 == 0
			local e, k = roadSpot(pos, front and 180 or 125, front and 290 or 230, spots, front and 150 or 105, front and vel or -vel)
			if e then
				local id = copCars[math.clamp(want.stars + rng:NextInteger(-1, 0), 1, #copCars)]
				if want.stars >= 5 and rng:NextNumber() < 0.5 then
					id = "Warden"
				end
				local pts = Roads.edges[e].pts
				-- it starts in the direction the way to you begins, not just roughly towards you
				local way = Roads.route(pts[k], pos)
				local ahead_ = way[#way]
				for _, q in way do
					if Util.dist2(q, pts[k]) > 24 then
						ahead_ = q
						break
					end
				end
				local along = pts[math.min(k + 1, #pts)] - pts[math.max(k - 1, 1)]
				local forward = along:Dot(ahead_ - pts[k]) >= 0
				local look = Teams.list.Police.look
				local u = startOnRoad(id, e, k, forward, { role = "cop", look = { paint = look.paint, plate = "COUNTY" }, livery = true, bar = "police" })
				if u then
					player:SetAttribute("CopCount", n + 1)
					u.target = player
					u.stars = want.stars
					u.root.AssemblyLinearVelocity = u.dir * (front and 60 or math.clamp(vel.Magnitude, 60, 130))
					u.model:SetAttribute("Siren", true)
					u.model:SetAttribute("Lights", true)
				end
			end
		end
	end
end

-- Whoever had this car on his device saw it further along than the server does, by the delay of his connection and the
-- moment it takes until he sees what the server sends. So it goes on from there, or it would jump back on his screen
local function catchUp(u, was: Player)
	local root = u.root
	local cf = root.CFrame
	local pos, dir = Late.pose(root, Late.of(was) + 0.08)
	if (pos - cf.Position).Magnitude > 1 and Pilot.room(u, pos) then
		local look = Util.flat(cf.LookVector)
		local turn = math.atan2(look:Cross(dir).Y, look:Dot(dir))
		root.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(UP, turn) * cf.Rotation
		u.pos = pos
	end
end

-- Whoever drives next to a car works it out on his own device. Then a crash is felt at once and both cars get their share
-- of it, instead of a message going to the server and back while you stand still. He keeps it until it is well away from him
local hand
function hand(u, now: number)
	local best, score = nil, 70
	if now > (u.keep or 0) then
		local pos, vel = u.root.Position, u.root.AssemblyLinearVelocity
		for _, p in Players:GetPlayers() do
			local m = Vehicles.of(p)
			local root = m and m.PrimaryPart
			if root and not root.Anchored then
				local rel = pos - root.Position
				local d = math.max(rel.Magnitude, 0.1)
				local closing = (root.AssemblyLinearVelocity - vel):Dot(rel / d)
				local s = d - math.max(closing, 0) * 1.1 - (p == u.owner and 80 or 0)
				if s < score then
					best, score = p, s
				end
			end
		end
	end
	if best == u.owner then
		-- a device that does not move the car it was given loses it again
		u.idle = best and u.go > 20 and math.abs(u.speed) < 1 and os.clock() > u.limp and (u.idle or 0) + 0.2 or 0
		if u.idle > 2 then
			u.idle, u.keep = 0, now + 4
			hand(u, now)
		end
		return
	end
	local was = u.owner
	u.owner, u.said, u.idle = best, nil, 0
	pcall(u.root.SetNetworkOwner, u.root, best)
	Chassis.set(u.body, best == nil)
	if was and not best and u.speed > 10 then
		catchUp(u, was)
	end
	u.model:SetAttribute("Cmd", V3(u.k, u.go, u.pull))
	u.model:SetAttribute("Sim", best and best.UserId or nil)
end

-- the dent a hit leaves on a car the server works out: on the side that was pushed in
local function bump(u, change: Vector3): string?
	local hard = change.Magnitude
	local depth = Impact.depth(hard, Impact.CAR)
	if depth < 0.03 then
		return nil
	end
	local into = u.root.CFrame:VectorToObjectSpace(change.Unit)
	local size = u.root.Size
	local reach = math.min(size.X / 2 / math.max(math.abs(into.X), 0.01), size.Z / 2 / math.max(math.abs(into.Z), 0.01))
	return string.format("%.1f,%.1f,%.1f,%.2f,0,%.2f,%.2f,1", -into.X * reach + rng:NextNumber(-1.4, 1.4), rng:NextNumber(0, 0.8), -into.Z * reach, into.X, into.Z, depth)
end

-- thrown by an explosion
function Npc.blast(at: Vector3, reach: number, power: number)
	for _, u in table.clone(units) do
		local to = u.root.Position - at
		local k = 1 - to.Magnitude / reach
		if k > 0 and to.Magnitude > 1 and not u.dead then
			-- back from the player's device first, or the push gets lost
			u.owner, u.said, u.handAt = nil, nil, os.clock() + 1.5
			u.model:SetAttribute("Sim", nil)
			pcall(u.root.SetNetworkOwner, u.root, nil)
			local out = Util.flat(to)
			local push = (out.Magnitude > 0.1 and out.Unit or V3(1, 0, 0)) * power * k
			u.root.AssemblyLinearVelocity += push + V3(0, power * 0.3 * k, 0)
			u.root.AssemblyAngularVelocity += V3(rng:NextNumber(-2, 2), rng:NextNumber(-3, 3), rng:NextNumber(-2, 2)) * k
			clash(u, push, bump(u, push), nil)
			Npc.hurt(u.model, 80 * k * k)
		end
	end
end

-- Where it is and which way it looks. A car on somebody's device: where that will be when the next command gets there
local function sense(u)
	local root = u.root
	if u.dead or not root.Parent then
		return
	end
	local pos, dir, vel = Late.pose(root, Late.of(u.owner))
	if u.owner then
		local way = pos - root.Position
		if way.Magnitude > 3 then
			-- it won't be behind a wall
			local hit = workspace:Raycast(root.Position + V3(0, 2, 0), way + way.Unit * 9, carParams)
			if hit and hit.Normal.Y < 0.6 then
				pos = root.Position + way.Unit * math.max(hit.Distance - 9, 0)
			end
		end
	end
	u.pos, u.dir = pos, dir
	local look = Util.flat(root.CFrame.LookVector)
	u.speed = look.Magnitude > 0.05 and root.AssemblyLinearVelocity:Dot(look.Unit) or 0
	-- Which way it really moves. In a corner every car drifts a little to the outside of where its nose points, in a slide a
	-- lot. A driver who steers by the nose thinks he makes the turn and runs wide
	local drift = 0
	if u.speed > 14 and vel.Magnitude > 14 then
		drift = math.clamp(math.atan2(dir:Cross(vel).Y, dir:Dot(vel)), -Pilot.Drift, Pilot.Drift)
	end
	u.way = drift == 0 and dir or CFrame.fromAxisAngle(UP, drift):VectorToWorldSpace(dir)
end

-- an empty car
local function parkedStep(u)
	command(u, 0, 0, 20)
end
local steps = { parked = parkedStep, cop = Cops.step, runner = runnerStep, hunter = hunterStep, traffic = trafficStep }

function Npc.start()
	Cops.start({ units = units, steer = steer, patrol = patrol, spot = anySpot, clearView = clearView, remove = Npc.remove })
	-- A device tells how a car it works out was hit. Npc.onRam is set by Combat: that car belongs to another player
	Net.on("Knock", { "Instance", "Vector3", "number", "string?" }, 9, function(player, model, change, spin, dent)
		local u = byModel[model]
		local mine = Vehicles.of(player)
		if not u then
			if mine and mine.PrimaryPart and Vehicles.driver(mine) == player and Npc.onRam then
				Npc.onRam(player, mine, model, change, spin, dent)
			end
			return
		end
		-- only about cars this device was asked to work out, and never more than a crash can do
		if u.owner ~= player or change.Magnitude > 260 then
			return
		end
		clash(u, Util.flat(change), dent, player)
		if u.kind == "hunter" and change.Magnitude > 14 then
			Net.send(player, "HitMark", "car")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(manage)
			if not ok then
				warn("[Npc]", err)
			end
		end
	end)
	-- the forces, in step with the physics engine
	RunService.PreSimulation:Connect(function(dt)
		local now = os.clock()
		for _, u in units do
			if not u.dead and not u.owner and u.root.Parent then
				local change = Chassis.step(u.body, math.min(dt, 0.1), u.k, u.go, u.pull, now < u.limp or u.hp <= 0)
				if change then
					clash(u, change, bump(u, change), nil)
				end
			end
		end
	end)
	-- the drivers, thirty times a second
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 1 / 30 then
			return
		end
		local step = math.min(acc, 0.15)
		acc = 0
		local now, clock = workspace:GetServerTimeNow(), os.clock()
		for _, u in units do
			sense(u)
		end
		Pilot.refresh(units, Vehicles.folder)
		for _, u in table.clone(units) do
			if not u.dead and u.root.Parent then
				if clock > (u.handAt or 0) then
					u.handAt = clock + 0.2
					hand(u, clock)
				end
				if u.honk and clock > u.honk then
					u.honk = clock < u.honk + 0.7 and u.honk or nil
					u.model:SetAttribute("Horn", u.honk and true or nil)
				end
				if not (u.gone and u.hp <= 0) then
					local ok, err = pcall(steps[u.kind] or trafficStep, u, step, now)
					if not ok then
						warn("[Npc step]", u.kind, err)
						Npc.remove(u)
					end
				end
			end
		end
	end)
end

return Npc
