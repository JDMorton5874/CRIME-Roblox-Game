--[[
	Cops: what a patrol car of the county knows and decides. How it drives is in Pilot and Npc.
	They only know what one of them sees. When nobody sees you they go to where you were last, and then search around it.
	On the road they drive in a line, each with room to the next, along the way you really took. They never circle anybody:
	one stops behind you, from three stars on a second one across your nose, everybody else waits further back on the road.
	They stay in their cars. Only police players can get out and arrest somebody by hand.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Chassis = require(Shared.Chassis)
local Path = require(Shared.Path)
local Util = require(Shared.Util)
local Smoke = require(script.Parent.Smoke)
local Pilot = require(script.Parent.Pilot)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local MPH = Config.MPH
local Cops = {}

-- what your stars bring you, from one to five
local topSpeed = { 92, 108, 126, 144, 160 }
local REPORT = { 16, 14, 11, 7, 5 } -- seconds between two calls from people who saw you
local SKILL = { 1, 1.1, 1.2, 1.26, 1.3 } -- how much of the grip they dare to use
local PULL = { 44, 48, 53, 58, 63 } -- how hard they accelerate
local KNOW = { 1.6, 2.2, 3, 4.5, 6 } -- seconds they still know where you went after the last one lost sight of you
local PUSH = { 0, 0.3, 0.65, 1, 1.15 } -- how much faster they get while they are behind
local TRAIL = 70 -- how many places of your way they remember, one every five studs
-- how they follow it
local T = {
	hold = 80, -- studs per second squared they plan corners with, times SKILL
	brakes = 46, -- and how hard they plan to brake
	look = 11, -- how far ahead they aim: studs, and seconds on top of that
	lead = 0.34,
	find = 13, -- studs from it to get on it, and to stay on it
	keep = 32,
	near = 55, -- studs behind you from which on they get faster, and over how many studs that grows
	span = 110,
	push = 1,
	pull = 1,
}
Cops.Tune = T
local kit: any -- units, steer, patrol, spot, clearView, remove: from Npc
local memory: { [Player]: any } = {}

function Cops.start(k)
	kit = k
end
function Cops.forget(player: Player)
	memory[player] = nil
end

local function know(player: Player, real: Vector3): any
	local m = memory[player]
	if not m then
		m = { pos = real, vel = Vector3.zero, at = os.clock(), call = os.clock(), slow = 0, trail = {} }
		memory[player] = m
	end
	return m
end

-- who is first in line. A car keeps its place unless another one is clearly closer
local function line(player: Player, m: any, goal: Vector3)
	local list = {}
	for _, u in kit.units do
		if u.kind == "cop" and u.target == player and u.hp > 0 then
			table.insert(list, { u, Util.dist2(u.pos, goal) + (u.rank or 9) * 14 })
		end
	end
	table.sort(list, function(a, b)
		return a[2] < b[2]
	end)
	for i, q in list do
		q[1].rank = i
	end
	m.count = #list
end

-- along the roads: where to steer to, and how fast it may be there
local function route(u, pos: Vector3, goal: Vector3, now: number, want: number): (Vector3, number)
	local t = Path.to(u, pos, goal, now)
	local to, allowed = Path.follow(t, pos, u.speed, 9 + math.max(u.speed, 0) * 0.3)
	return Pilot.lane(u, t.p, t.s, t.at, t.n, to, math.min(allowed, want))
end

-- the way you take, for those behind you
local function remember(m: any, at: Vector3)
	local t = m.trail
	local last = t[#t]
	local d = last and (at - last).Magnitude or math.huge
	if d > 60 then
		table.clear(t) -- you were moved, or they lost you for a while
	end
	if d > 5 then
		table.insert(t, at)
		if #t > TRAIL then
			table.remove(t, 1)
		end
	end
end

--[[
	Follows that way. Returns where to steer to, how far it is to you along it, how fast the bends allow and the line
	itself, or nothing for a car that is not on it. Of all places close by it takes the last one, so a detour of yours gets cut short.
]]
local function track(u, m: any, pos: Vector3, goal: Vector3): (Vector3?, number, number, any)
	local t = m.trail
	local at = nil
	local wide, best = u.on and T.keep or T.find, nil
	for i = #t, 1, -1 do
		local d = Util.dist2(t[i], pos)
		if d < T.find and math.abs(t[i].Y - pos.Y) < 9 then
			at = i
			break
		elseif d < (best or wide) and math.abs(t[i].Y - pos.Y) < 9 then
			at, best = i, d -- slid off it in a corner: back to the closest piece
		end
	end
	u.on = at ~= nil
	if not at then
		return nil, 0, 0, nil
	end
	-- you came back this way: it has to turn around first
	local way = Util.flat((t[at + 1] or goal) - (t[at - 1] or t[at]))
	if way.Magnitude > 1 and way.Unit:Dot(u.dir) < -0.2 then
		u.on = false
		return nil, 0, 0, nil
	end
	local reach = T.look + math.max(u.speed, 0) * T.lead
	local gap, to, allowed = 0, nil, math.huge
	local last = t[at]
	local line = { p = { last }, s = { 0 } }
	for i = at + 1, #t + 1 do
		local p = t[i] or goal
		local d = Util.dist2(p, last)
		if not to and gap + d >= reach then
			to = last:Lerp(p, (reach - gap) / math.max(d, 0.01))
		end
		gap += d
		last = p
		table.insert(line.p, p)
		table.insert(line.s, gap)
		-- how much it bends here, over 40 studs so a wobble of yours does not count, and what that means for now
		local a, c = t[i - 4], t[i + 4]
		if a and c and i > at + 1 then
			local v1, v2 = Util.flat(p - a), Util.flat(c - p)
			local l1, l2 = v1.Magnitude, v2.Magnitude
			if l1 > 8 and l2 > 8 then
				local bend = math.acos(math.clamp(v1:Dot(v2) / (l1 * l2), -1, 1)) / ((l1 + l2) / 2) * 1.15
				allowed = math.min(allowed, math.sqrt(math.max(400, T.hold * u.skill / math.max(bend, 0.0004)) + 2 * T.brakes * gap))
			end
		end
	end
	return to or goal + m.face * (reach - gap), gap, allowed, line
end

local function chase(u, dt, m, goal, vel, top)
	local pos = u.pos
	local pace, rank = vel.Magnitude, u.rank or 1
	local f = m.face
	local r = f:Cross(UP)
	local dist = Util.dist2(pos, goal)

	u.doing = m.halted and "stop" or "chase"
	if m.halted then
		-- you stopped: one behind you, a little to the side. The others keep back
		local across = rank == 2 and u.stars >= 3
		local slot = across and goal + f * 24 + r * 4 or goal - f * (22 + (rank - 1) * 23) + r * (rank % 2 == 0 and 4 or -3)
		local stopAt = rank == 1 and 24 or across and 27 or 26 + (rank - 1) * 20
		if u.sees and dist < stopAt or Util.dist2(pos, slot) < 6 then
			u.held = true
		elseif dist > stopAt + 22 then
			u.held = false
		end
		if u.held then
			kit.steer(u, pos + u.dir * 20, 0, dt, 30)
			return
		end
		local left = math.min(Util.dist2(pos, slot), dist - stopAt + 4)
		kit.steer(u, slot, Pilot.ahead(u, math.clamp(left * 1.4, 7, 70)), dt, 32, { road = m.road })
		return
	end
	u.held = false
	local back, side = 25 + pace * 0.11, rank % 2 == 0 and 4 or -2
	if rank == 2 and u.stars >= 4 then
		back, side = -34, 3 -- gets in front and takes the speed out of you
	elseif rank == 2 and u.stars == 3 then
		back, side = 3, m.side * 13
	else
		back += (rank - 1) * 25
	end
	-- next to you or in front of you only on a straight piece of road
	local free = rank ~= 2 or u.stars < 3 or not m.straight or pace < 30
	if free then
		if back < 20 then
			back = 50 + pace * 0.11
		end
		local to, gap, allowed, line = track(u, m, pos, goal)
		if to then
			local want = math.clamp(pace + (gap - back) * 0.8, 0, math.min(top, allowed))
			to, want = Pilot.lane(u, line.p, line.s, 1, #line.p, to, want)
			kit.steer(u, to, want, dt, u.pullBest, { road = m.road })
			return
		end
	end
	if u.dir:Dot(f) < -0.1 then
		u.doing = "turn"
		local to = Util.flat(goal - pos)
		if to:Dot(u.dir) > 24 and to:Dot(f) < 0 then
			-- you come towards it: past you on its own side of the road, then around
			kit.steer(u, goal - r * 9 + u.dir * 8, Pilot.ahead(u, math.min(top, 45)), dt, 34, { road = m.road })
		else
			kit.steer(u, goal, 45, dt, 40, { road = m.road })
		end
		return
	end
	u.doing = "direct"
	local slot = goal - f * back + r * side
	local along = (slot - pos):Dot(f)
	kit.steer(u, slot + f * (16 + pace * 0.42), Pilot.ahead(u, math.clamp(pace + along * 0.8, 0, top)), dt, u.pullBest, { road = m.road })
end

function Cops.step(u, dt: number, now_: number)
	local target = u.target
	local real = target and target.Parent and Vehicles.position(target)
	if not real then
		kit.patrol(u, dt, now_)
		return
	end
	local now, pos = os.clock(), u.pos
	local model = Vehicles.with(target)
	-- where you were a moment ago is known, and that is the way they follow. They aim for where you are by now
	local soon = Vehicles.soon(target) or real
	local root = model and model.PrimaryPart
	local vel = root and Util.flat(root.AssemblyLinearVelocity) or Vector3.zero
	local far = Util.dist2(pos, real)
	local m = know(target, real)

	-- eyes: they look forward and to the sides, behind them only when you are close
	if now > (u.nextLook or 0) then
		u.nextLook = now + 0.15
		local to = Util.flat(real - pos)
		u.sees = far < Config.SightRange and (far < 45 or u.dir:Dot(to.Unit) > -0.3) and not Smoke.covers(real) and kit.clearView(u.root.Position + V3(0, 3, 0), real + V3(0, 2.5, 0))
	end
	if u.sees then
		m.pos, m.vel, m.at, m.met = soon, vel, now, true
		remember(m, real)
		if vel.Magnitude > 12 then
			m.face = vel.Unit
		elseif root and not m.face then
			m.face = Util.flat(root.CFrame.LookVector).Unit
		end
	elseif not m.met then
		-- until the first of them sees you, the dispatcher knows where you are
		m.pos, m.vel, m.at = real, vel, now
		remember(m, real)
		if vel.Magnitude > 12 then
			m.face = vel.Unit
		end
	elseif now - m.call > REPORT[math.clamp(u.stars or 1, 1, 5)] and now - m.at > KNOW[math.clamp(u.stars or 1, 1, 5)] + 2 then
		-- somebody calls: he was here a moment ago
		m.call = now
		m.pos, m.vel = real + V3(math.random(-40, 40), 0, math.random(-40, 40)), Vector3.zero
		m.hunt = nil
	end
	m.face = m.face or u.dir
	if now > (m.nextLine or 0) then
		m.nextLine = now + 0.5
		line(target, m, m.pos)
		-- are you standing still?
		local moved = m.stopAt and Util.dist2(m.stopAt, m.pos) or 0
		m.slow = m.vel.Magnitude < 9 * MPH and m.slow + 0.5 or 0
		if m.halted and (moved > 24 or m.vel.Magnitude > 16 * MPH) then
			m.halted, m.slow = false, 0
		elseif not m.halted and m.slow >= 1 then
			m.halted, m.stopAt = true, m.pos
		end
		-- the side with a road under it, for the one who drives next to you
		local r = m.face:Cross(UP)
		local function paved(p: Vector3): boolean
			local hit = Vehicles.ground(p)
			return hit ~= nil and hit.Instance ~= workspace.Terrain
		end
		m.road = paved(m.pos)
		local t = m.trail
		local a, b, c = t[#t - 14], t[#t - 7], t[#t]
		m.straight = a ~= nil and Util.flat(b - a).Magnitude > 20 and Util.flat(c - b).Magnitude > 20 and Util.flat(b - a).Unit:Dot(Util.flat(c - b).Unit) > 0.985
		m.side = paved(m.pos + r * 14) and 1 or -1
	end
	local stars = math.clamp(u.stars or 1, 1, 5)
	local top = topSpeed[stars] * MPH
	local age = now - m.at
	-- whoever is behind drives a little better than he really could. Next to you everything is as it should be
	-- It fades slowly, because a corner planned with more grip than there is when it gets there ends in a wall
	local push = PUSH[stars] * T.push * math.clamp((far - T.near) / T.span, 0, 1)
	push = math.max(push, (u.push or 0) - dt * 0.25)
	u.push = push
	Chassis.push(u.body, push)
	u.model:SetAttribute("Push", math.round(push * 10) / 10)
	u.skill, u.pullBest, u.stunts = SKILL[stars] * (1 + push * Chassis.Push), PULL[stars] * T.pull * (1 + push * Chassis.Push), stars >= 2

	if age < KNOW[stars] then
		m.hunt = nil
		if age > 0.2 then
			-- around the corner: they heard your tires, and there are only so many ways to go
			m.pos, m.vel = soon, vel
			if vel.Magnitude > 12 then
				m.face = vel.Unit
			end
			remember(m, real)
		end
		local goal = m.pos
		local dist = Util.dist2(pos, goal)
		if dist < (u.sees and 110 or 40) and math.abs(goal.Y - pos.Y) < 22 then
			u.path = nil
			chase(u, dt, m, goal, m.vel, top)
		else
			-- far away nobody sees how he does it: he hurries more
			local hurry = math.clamp((dist - 140) / 160, 0, 1)
			-- fast enough to catch up, but not three times as fast as you through the middle of town
			local fast = math.min(top * 1.15, math.max(vel.Magnitude * 1.6, 110 + stars * 9))
			-- on the way you took he takes the same way, corner by corner. Everybody else comes along the roads
			local to, _, allowed, line = track(u, m, pos, goal)
			if to then
				u.doing = "trail"
				u.path = nil
				to, fast = Pilot.lane(u, line.p, line.s, 1, #line.p, to, math.min(fast, allowed))
			else
				u.doing = "come"
				to, fast = route(u, pos, goal, now, fast)
			end
			kit.steer(u, to, fast, dt, u.pullBest + hurry * 16, { road = true })
		end
	else
		u.doing = "search"
		-- lost: each one searches somewhere else, first where you were going, then around it
		if not u.hunt or u.huntOf ~= m.call or Util.dist2(pos, u.hunt) < 34 or now > (u.huntEnd or 0) then
			local first = u.huntOf ~= m.call and (u.rank or 1) == 1
			u.hunt = first and m.pos + m.vel * 1.5 or kit.spot(m.pos, 70, 230) or m.pos
			u.huntOf, u.huntEnd = m.call, now + 12
			u.nextRoute = 0
		end
		local to, want = route(u, pos, u.hunt, now, math.min(top, 62 * MPH))
		kit.steer(u, to, want, dt, 30, { road = true })
	end

	-- wedged for good, or left far behind: another car takes over
	u.stuck = (u.speed < 4 and not u.held and far > 80) and u.stuck + dt or 0
	u.lost = (far > 420 or far > 260 and age > 4) and (u.lost or 0) + dt or 0
	if u.stuck > 7 or u.lost > 1.5 or far > 720 then
		kit.remove(u)
	end
end

return Cops
