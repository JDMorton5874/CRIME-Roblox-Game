local UP = Vector3.new(0, 1, 0)
local V3 = Vector3.new
local function clamp(x, a, b) return math.max(a, math.min(b, x)) end
-- one car on a path with the driver's and the car's formulas
function drive(raw, o)
	local t = PATH.make(raw, { side = 6, round = o.round or 28, grip = 78 * o.skill, brakes = o.plan or 46 })
	local pos, yaw = t.p[1], 0
	local d = t.p[3] - t.p[1]
	yaw = math.atan2(-d.X, -d.Z)
	local f0 = turned(V3(0, 0, -1), yaw)
	local v, w = f0 * o.v0, 0
	local a, b, half, I = 4.9, 4.7, 0.5, (15 * 15 + 7 * 7) / 12
	local k, worst, slip, time, vmin, vmax = 0, 0, 0, 0, 1e9, 0
	local out = {}
	while PATH.left(t) > 12 and time < 30 do
		local f = turned(V3(0, 0, -1), yaw)
		local r = f:Cross(UP)
		local vl = v:Dot(f)
		-- 30 times a second the driver looks, 11 times he changes his mind
		if math.floor(time * 30 + 1e-6) ~= math.floor((time - 1 / 60) * 30 + 1e-6) then
			local to, allowed = PATH.follow(t, pos, vl, (o.a0 or 9) + math.max(vl, 0) * (o.a1 or 0.3))
			go = math.min(allowed, o.top or 170)
			if time >= (nextThink or 0) then
				nextThink = time + (o.think or 0.09)
				local sp = math.max(math.abs(vl), 9)
				local most = math.min(1 / 15, 80 * o.skill / (sp * sp))
				local rel = UTIL.flat(to - pos)
				local ang = math.atan2(f:Cross(rel).Y, f:Dot(rel))
				k = math.abs(ang) > 1.5 and (ang > 0 and most or -most) or clamp(2 * math.sin(ang) / math.max(rel.Magnitude, 0.1), -most, most)
				safe = math.huge
				if math.abs(ang) > 0.8 and sp > 30 then safe = math.max(24, sp * 0.86) end
			end
			go = math.min(go, safe)
			worst = math.max(worst, t.off)
			if o.log and time > (o.from or 0) then table.insert(out, string.format("%.2f at %.0f,%.0f v %.0f go %.0f k %.3f off %.1f yawrate %.2f slip %.2f", time, pos.X, pos.Z, vl, go, k, t.off, w, math.atan2(v:Dot(r), vl))) end
		end
		local vf, vb = v - r * (w * a), v + r * (w * b)
		local need = (go - vl) * (go < vl and 8 or 3.5)
		local along = need > 0 and math.min(need, (o.pull or 58) * clamp(1.25 - math.abs(vl) / 330, 0.4, 1.2)) or math.max(need, -64)
		local fdir = turned(f, clamp(math.atan(k * (a + b)), -0.65, 0.65))
		local share = along * vl < 0 and 0.56 or 0
		local Ff = tire(vf, fdir, fdir:Cross(UP), along * share, half, o.grip)
		local Fb = tire(vb, f, r, along * (1 - share), half, o.grip * 1.08)
		-- torque around the up axis
		local T = (f * a):Cross(Ff).Y + (f * -b):Cross(Fb).Y
		for _ = 1, 4 do
			v += (Ff + Fb) / 240
			w += T / I / 240
			pos += v / 240
			yaw += w / 240
		end
		slip = math.max(slip, math.abs(math.atan2(v:Dot(r), math.max(vl, 1))))
		time += 1 / 60
		if vl > 5 then vmin = math.min(vmin, vl) vmax = math.max(vmax, vl) end
	end
	nextThink = nil
	return string.format("%s: worst %.1f off the line, slide %.0f deg, slowest %.0f mph, fastest %.0f, %.1f s", o.name, worst, math.deg(slip), vmin / 1.2, vmax / 1.2, time), out
end
-- a block downtown: 240 studs, right turn, 240, left turn, 240
local raw = {}
for i = 0, 20 do table.insert(raw, V3(0, 0, -12 * i)) end
for i = 1, 20 do table.insert(raw, V3(12 * i, 0, -240)) end
for i = 1, 20 do table.insert(raw, V3(240, 0, -240 - 12 * i)) end
local push = { 0, 0.3, 0.65, 1, 1.15 }
for s, skill in { 1, 1.1, 1.2, 1.26, 1.3 } do
	for _, p in { 0, push[s] } do
		print((drive(raw, { name = "stars " .. s .. " push " .. p, skill = skill * (1 + p * 0.4), grip = 116 * (1 + p * 0.4), v0 = 60 })))
	end
end
print((drive(raw, { name = "traffic grip", skill = 1, grip = 84, v0 = 40 })))
print("grip gone mid-corner:")
for _, g in { 0.95, 0.85, 0.75, 0.65 } do print((drive(raw, { name = "grip x " .. g, skill = 1.3 * 1.46, grip = 116 * 1.46 * g, v0 = 60 }))) end
