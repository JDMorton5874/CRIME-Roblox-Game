--[[
	Cops: what a patrol car of the county knows and decides. How it drives is in Pilot and Npc.
	They only know what one of them sees. When nobody sees you they go to where you were last, and then search around it.
	On the road they drive in a line, each with room to the next. They never circle anybody: one stops behind you, from
	three stars on a second one across your nose, everybody else waits further back on the road.
	They stay in their cars. Only police players can get out and arrest somebody by hand.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Roads = require(Shared.Roads)
local Util = require(Shared.Util)
local Smoke = require(script.Parent.Smoke)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local MPH = Config.MPH
local Cops = {}

local topSpeed = { 88, 104, 122, 140, 158 }
local REPORT = { 16, 14, 12, 9, 7 } -- seconds between two calls from people who saw you, by stars
local kit: any -- units, steer, follow, ahead, bendSpeed, patrol, spot, clearView: from Npc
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
		m = { pos = real, vel = Vector3.zero, at = os.clock(), call = os.clock(), slow = 0 }
		memory[player] = m
	end
	return m
end

-- who is first in line. A car keeps its place unless another one is clearly closer
local function line(player: Player, m: any, goal: Vector3)
	local list = {}
	for _, u in kit.units do
		if u.kind == "cop" and u.target == player and u.hp > 0 then
			table.insert(list, { u, Util.dist2(u.root.Position, goal) + (u.rank or 9) * 14 })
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

local function route(u, pos: Vector3, goal: Vector3, now: number)
	if now > (u.nextRoute or 0) or #u.queue == 0 then
		u.nextRoute = now + 1.4
		u.queue = {}
		local pts = Roads.route(pos, goal)
		for i, p in pts do
			local n = pts[i + 1]
			local off = Vector3.zero
			if n and Util.flat(n - p).Magnitude > 0.1 then
				off = Util.flat(n - p).Unit:Cross(UP) * 6 -- the right lane
			end
			table.insert(u.queue, { p = p + off })
		end
	end
	kit.follow(u, pos)
end

local function chase(u, dt, m, goal, vel, top)
	local pos = u.root.Position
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
		kit.steer(u, slot, math.clamp(left * 1.4, 7, 70), dt, 32, { road = m.road })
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
	local slot = goal - f * back + r * side
	local along = (slot - pos):Dot(f)
	local want = math.clamp(pace + along * 0.8, 0, top)
	if u.dir:Dot(f) < -0.1 then
		-- pointing the wrong way: turns round first
		u.doing = "turn"
		kit.steer(u, goal, math.min(want, 40), dt, 34, { road = m.road })
		return
	end
	kit.steer(u, slot + f * (16 + pace * 0.42), want, dt, 48, { road = m.road })
end

function Cops.step(u, dt: number, now_: number)
	local target = u.target
	local real = target and target.Parent and Vehicles.position(target)
	if not real then
		kit.patrol(u, dt, now_)
		return
	end
	local now, pos = os.clock(), u.root.Position
	local model = Vehicles.of(target)
	local root = model and model.PrimaryPart
	local vel = root and Util.flat(root.AssemblyLinearVelocity) or Vector3.zero
	local far = Util.dist2(pos, real)
	local m = know(target, real)

	-- eyes: they look forward and to the sides, behind them only when you are close
	if now > (u.nextLook or 0) then
		u.nextLook = now + 0.15
		local to = Util.flat(real - pos)
		u.sees = far < Config.SightRange and (far < 45 or u.dir:Dot(to.Unit) > -0.3) and not Smoke.covers(real) and kit.clearView(pos + V3(0, 3, 0), real + V3(0, 2.5, 0))
	end
	if u.sees then
		m.pos, m.vel, m.at, m.met = real, vel, now, true
		if vel.Magnitude > 12 then
			m.face = vel.Unit
		elseif root and not m.face then
			m.face = Util.flat(root.CFrame.LookVector).Unit
		end
	elseif not m.met then
		-- until the first of them sees you, the dispatcher knows where you are
		m.pos, m.vel, m.at = real, vel, now
		if vel.Magnitude > 12 then
			m.face = vel.Unit
		end
	elseif now - m.call > REPORT[math.clamp(u.stars or 1, 1, 5)] and now - m.at > 3 then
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
		m.side = paved(m.pos + r * 14) and 1 or -1
	end
	local top = topSpeed[math.clamp(u.stars or 1, 1, 5)] * MPH
	local age = now - m.at

	if age < 1.5 then
		m.hunt = nil
		local goal = m.pos + m.vel * age
		local dist = Util.dist2(pos, goal)
		if dist < (u.sees and 110 or 40) and math.abs(goal.Y - pos.Y) < 22 then
			u.queue = {}
			u.nextRoute = 0
			chase(u, dt, m, goal, m.vel, top)
		else
			u.doing = "come"
			route(u, pos, goal, now)
			-- far away nobody sees how he does it: he hurries more
			local hurry = math.clamp((dist - 140) / 160, 0, 1)
			local want = math.min(kit.bendSpeed(u, pos, top) * (1.2 + hurry * 0.35), top * 1.15)
			kit.steer(u, kit.ahead(u, pos, 18 + u.speed * 0.42), want, dt, 46 + hurry * 20, { road = true })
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
		route(u, pos, u.hunt, now)
		kit.steer(u, kit.ahead(u, pos, 18 + u.speed * 0.42), kit.bendSpeed(u, pos, math.min(top, 62 * MPH)), dt, 30, { road = true })
	end

	-- wedged for good, or left far behind: another car takes over
	u.stuck = (u.speed < 4 and not u.held and far > 80) and u.stuck + dt or 0
	u.lost = far > 420 and (u.lost or 0) + dt or 0
	if u.stuck > 7 or u.lost > 2.5 or far > 720 then
		kit.remove(u)
	end
end

return Cops
