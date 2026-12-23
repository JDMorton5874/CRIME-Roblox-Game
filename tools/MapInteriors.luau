--[[
	MapInteriors: the four buildings you can walk into in this version.
	County Police HQ, Rescue 18, the Mercy Hospital emergency room and The Loadout (gun shop).
	Each one is laid out in its own space: x to the right, z towards the entrance, y = 0 on the pavement.
]]
local CollectionService = game:GetService("CollectionService")
local Props = require(script.Parent.Props)
local B = require(script.Parent.Build)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local rad = math.rad
local FLOOR = 0.3
local In = {}

local function room(parent, name, origin)
	local m = B.model(parent, name)
	local o = { model = m, origin = origin }

	-- box standing on y
	function o.p(x, y, z, sx, sy, sz, color, mat, variant, props)
		return B.part(m, origin * CFrame.new(x, y + sy / 2, z), V3(sx, sy, sz), color, mat, variant, props)
	end

	function o.prop(prop, x, z, yaw, y, props)
		return Props.put(m, prop, origin * CFrame.new(x, y or FLOOR, z) * CFrame.Angles(0, rad(yaw or 0), 0), 1, props)
	end

	-- something you would bump into
	function o.solid(prop, x, z, yaw, y)
		return o.prop(prop, x, z, yaw, y, { CanCollide = true, CanQuery = true })
	end

	-- Straight wall along x or z with holes in it.
	-- A hole is { centre, width, height, sill = height of its bottom edge, glass = true }
	function o.wall(axis, at, from, to, h, t, color, mat, holes, variant)
		local list = holes or {}
		table.sort(list, function(a, b)
			return a[1] < b[1]
		end)
		local function put(a, b, y0, y1, isGlass)
			if b - a < 0.05 or y1 - y0 < 0.05 then
				return
			end
			local mid, len = (a + b) / 2, b - a
			local tt = isGlass and 0.2 or t
			local p
			if axis == "x" then
				p = o.p(mid, y0, at, len, y1 - y0, tt, color, mat, variant)
			else
				p = o.p(at, y0, mid, tt, y1 - y0, len, color, mat, variant)
			end
			if isGlass then
				p.Material = Mat.Glass
				p.MaterialVariant = ""
				p.Color = rgb(168, 206, 220)
				p.Transparency = 0.72
			end
		end
		local x = from
		for _, g in list do
			local a, b = g[1] - g[2] / 2, g[1] + g[2] / 2
			local y0 = g.sill or 0
			put(x, a, 0, h)
			put(a, b, 0, y0)
			put(a, b, y0 + g[3], h)
			if g.glass then
				put(a, b, y0, y0 + g[3], true)
			end
			x = b
		end
		put(x, to, 0, h)
	end

	-- ceiling light that is always on
	function o.lamp(x, y, z, sx, sz, range, bright, color)
		local n = B.neon(m, origin * CFrame.new(x, y, z), V3(sx, 0.2, sz), rgb(255, 252, 244))
		local l = Instance.new("PointLight")
		l.Range = range or 30
		l.Brightness = bright or 1.1
		l.Color = color or rgb(255, 246, 230)
		l.Shadows = false
		l.Parent = n
		return n
	end

	function o.sign(x, y, z, face, w, h, text, opts)
		return B.sign(m, origin * CFrame.new(x, y, z) * B.dirs[face], w, h, text, opts)
	end

	-- glowing pad that does something when you stand on it
	function o.pad(tag, x, z, sx, sz, color, attrs)
		local p = o.p(x, FLOOR, z, sx, 0.12, sz, color, Mat.Neon, nil, { CanCollide = false, CanQuery = false, Transparency = 0.45, Name = tag })
		for k, v in attrs or {} do
			p:SetAttribute(k, v)
		end
		CollectionService:AddTag(p, tag)
		return p
	end

	function o.spot(kind, x, z, yaw, tier, label)
		B.spot(kind, origin * CFrame.new(x, FLOOR, z) * CFrame.Angles(0, rad(yaw or 0), 0), tier or 1, label)
	end
	return o
end

local gold = rgb(236, 192, 84)

-- ------------------------------------------------------------- police

function In.police(parent, x, y, z)
	local o = room(parent, "PoliceHQ", CFrame.new(x, y, z))
	local navy, white, soft = rgb(28, 48, 92), rgb(228, 232, 238), rgb(206, 212, 220)
	local H = 14

	-- floors
	o.p(0, 0, 0, 156, FLOOR, 60, rgb(176, 184, 194), Mat.SmoothPlastic, nil, { Reflectance = 0.04 })
	o.p(-52, FLOOR, 16, 51, 0.04, 27, rgb(92, 98, 108), Mat.DiamondPlate, nil, B.ghost)
	o.p(52, FLOOR, 16, 51, 0.04, 27, rgb(44, 62, 104), Mat.Fabric, nil, B.ghost)
	o.p(42, FLOOR, -18.4, 64, 0.04, 22, rgb(150, 152, 154), Mat.Concrete, nil, B.ghost)

	-- outside walls
	o.wall("x", 29.4, -78, 78, H, 1.2, white, Mat.Concrete, {
		{ 0, 16, 10.5 },
		{ -17, 13, 7, sill = 3, glass = true },
		{ 17, 13, 7, sill = 3, glass = true },
		{ -52, 34, 2.4, sill = 9.6, glass = true },
		{ 52, 38, 6.4, sill = 3.6, glass = true },
	})
	o.wall("x", -29.4, -78, 78, H, 1.2, white, Mat.Concrete, { { 18, 5, 1.6, sill = 10, glass = true }, { 34, 5, 1.6, sill = 10, glass = true }, { 50, 5, 1.6, sill = 10, glass = true }, { 66, 5, 1.6, sill = 10, glass = true }, { -56, 24, 2, sill = 10, glass = true } })
	o.wall("z", -77.4, -28.8, 28.8, H, 1.2, white, Mat.Concrete, {})
	o.wall("z", 77.4, -28.8, 28.8, H, 1.2, white, Mat.Concrete, { { 16, 16, 6.4, sill = 3.6, glass = true } })
	for _, s in { -1, 1 } do
		o.p(0, 12.8, s * 30.2, 157.6, 1.4, 0.6, navy, Mat.SmoothPlastic)
		o.p(s * 78.4, 12.8, 0, 0.6, 1.4, 60, navy, Mat.SmoothPlastic)
	end
	-- inside walls
	o.wall("x", 2, -76.8, 76.8, H, 0.8, soft, Mat.SmoothPlastic, { { -52, 8, 9.5 }, { -20, 7, 9.5 }, { 20, 7, 9.5 }, { 52, 8, 9.5 } })
	o.wall("x", -7, -76.8, 10, H, 0.8, soft, Mat.SmoothPlastic, { { -56, 8, 9.5 }, { -9, 7, 9.5 }, { -23, 12, 4.6, sill = 4, glass = true } })
	o.wall("z", -26, 2.4, 28.8, H, 0.8, soft, Mat.SmoothPlastic, {})
	o.wall("z", 26, 2.4, 28.8, H, 0.8, soft, Mat.SmoothPlastic, {})
	o.wall("z", -34, -28.8, -7.4, H, 0.8, soft, Mat.SmoothPlastic, {})
	o.wall("z", 10, -28.8, -6.6, H, 0.8, soft, Mat.SmoothPlastic, {})
	o.p(0, 13.7, 0, 155, 0.4, 58, rgb(240, 242, 244), Mat.SmoothPlastic, nil, { CastShadow = false })

	-- cells
	for k = 0, 3 do
		local cx = 18 + k * 16
		o.wall("z", cx + 8, -28.8, -6.6, H, 0.8, rgb(160, 164, 170), Mat.Concrete, {})
		o.solid("Bars", cx - 3.6, -7, 0, FLOOR)
		-- the door stands open
		o.prop("Bars", cx + 7.2, -3.4, 90, FLOOR)
		o.p(cx, 13.3, -7, 16, 0.7, 0.8, navy, Mat.SmoothPlastic)
		o.solid("CellBunk", cx - 2.6, -27, 0)
		o.sign(cx - 3.6, 11.4, -6.5, "S", 2.4, 1.8, tostring(k + 1), { color = rgb(20, 24, 34), back = gold, lit = false })
		o.lamp(cx, 13.5, -18, 5, 2, 18, 0.7, rgb(226, 238, 255))
		o.spot("cell", cx + 3, -18, 180, 1, "Cell " .. (k + 1))
	end

	-- lobby
	o.solid("DeskPolice", 0, 9, 180)
	o.sign(0, 10.6, 2.7, "S", 26, 4, "COUNTY POLICE", { color = gold, back = navy, glow = 1.6 })
	o.solid("WaitSeats", -23.4, 21, -90)
	o.solid("WaitSeats", 23.4, 21, 90)
	o.solid("Plant", -23, 26.6, 0)
	o.solid("Plant", 23, 26.6, 0)
	o.pad("TeamPad", 0, 17.4, 9, 7, rgb(80, 150, 255), { Team = "Police" })
	local board = o.sign(25.3, 8, 12, "W", 12, 6.6, "WANTED", { color = rgb(255, 224, 150), back = rgb(56, 40, 30), glow = 1.4 })
	board.Name = "WantedBoard"
	CollectionService:AddTag(board, "WantedBoard")
	o.sign(-25.3, 8, 12, "E", 12, 6.6, "PROTECT.\nSERVE.\nDRIVE FAST.", { color = rgb(255, 255, 255), back = navy, glow = 1.3 })
	for _, lx in { -14, 14 } do
		o.lamp(lx, 13.5, 16, 10, 3, 30, 1.1)
	end

	-- armory
	o.solid("GunRack", -66, 28.2, 0)
	o.solid("GunRack", -52, 28.2, 0)
	o.solid("GunRack", -38, 28.2, 0)
	o.solid("VestRack", -75.4, 14, -90)
	o.solid("AmmoShelf", -28, 14, 90)
	o.pad("GearPad", -52, 14, 14, 9, rgb(80, 150, 255), { Team = "Police" })
	o.sign(-52, 11.4, 1.4, "N", 9, 1.8, "ARMORY", { color = gold, back = navy })
	o.lamp(-52, 13.5, 16, 18, 3, 34, 1.1)

	-- briefing room
	o.sign(76.5, 7.6, 16, "W", 17, 8.4, "TODAY'S BRIEFING\nHot cars are leaving through the docks.\nStay close. Do not ram the taco truck.", { color = rgb(200, 230, 255), back = rgb(12, 26, 52), glow = 1.6 })
	o.solid("Podium", 70, 8.4, 90)
	for r = 0, 2 do
		for q = 0, 4 do
			o.prop("MeetChair", 40 + r * 7, 6.4 + q * 4.8, -90)
		end
	end
	o.sign(52, 11.4, 1.4, "N", 9, 1.8, "BRIEFING", { color = gold, back = navy })
	o.lamp(52, 13.5, 16, 18, 3, 34, 1)

	-- corridor, locker room, interview room
	for _, cx in { -52, 0, 46 } do
		o.lamp(cx, 13.5, -2.5, 12, 1.4, 24, 0.8)
	end
	o.solid("Printer", 10.6, 0.2, 0)
	o.solid("Lockers", -68, -27.6, 180)
	o.solid("Lockers", -55, -27.6, 180)
	o.solid("Lockers", -42, -27.6, 180)
	o.solid("Bench", -56, -18, 0)
	o.sign(-56, 11.4, -6.4, "S", 9, 1.8, "LOCKERS", { color = gold, back = navy })
	o.lamp(-56, 13.5, -18, 14, 2.4, 28, 0.9)
	o.solid("InterviewTable", -13, -18, 0)
	o.prop("MeetChair", -13, -14.6, 0)
	o.prop("MeetChair", -13, -21.4, 180)
	o.sign(-9, 11.4, -6.4, "S", 7, 1.8, "INTERVIEW", { color = gold, back = navy })
	o.lamp(-13, 7.7, -18, 0.4, 0.4, 20, 1, rgb(255, 224, 176))

	-- upper floors, porch and signs
	o.p(0, H, 0, 156, 24, 60, white, Mat.Concrete, "FacadeOffice")
	o.p(0, H + 24, 0, 158, 2, 62, navy, Mat.SmoothPlastic)
	o.p(-48, H + 26, 0, 48, 24, 48, white, Mat.Concrete, "FacadeOffice")
	o.p(-48, H + 50, 0, 50, 2, 50, navy, Mat.SmoothPlastic)
	o.p(0, 12, 36, 34, 1.4, 14, navy, Mat.SmoothPlastic)
	for _, s in { -15, 15 } do
		o.p(s, 0, 41, 1.6, 12, 1.6, white, Mat.Concrete)
	end
	o.sign(0, 21, 30.7, "S", 74, 9, "COUNTY POLICE", { color = rgb(255, 255, 255), back = navy, glow = 2.4, far = 900 })
	o.sign(0, 21, -30.7, "N", 74, 9, "COUNTY POLICE", { color = rgb(255, 255, 255), back = navy, glow = 2.4, far = 900 })
	for _, s in { { -15, rgb(255, 44, 40) }, { 15, rgb(60, 120, 255) } } do
		B.light(B.neon(o.model, o.origin * CFrame.new(s[1], 14.6, 41), V3(2.4, 2.4, 2.4), s[2], "NightNeon"), 26, 2, s[2])
	end
	o.lamp(0, 11.8, 36, 12, 2, 24, 0.9)
	local pad = B.part(o.model, o.origin * CFrame.new(42, H + 26.4, 0) * CFrame.Angles(0, 0, math.pi / 2), V3(0.8, 46, 46), rgb(58, 60, 66), Mat.Concrete)
	pad.Shape = Enum.PartType.Cylinder
	B.sign(o.model, o.origin * CFrame.new(42, H + 26.9, 0) * CFrame.Angles(math.pi / 2, 0, 0), 20, 20, "H", { clear = true, color = rgb(255, 214, 60), glow = 1.2 })
	o.prop("Helicopter", 42, 0, 30, H + 26.8)
	return o
end

-- ------------------------------------------------------ fire and rescue

function In.rescue(parent, x, y, z)
	local o = room(parent, "Rescue18", CFrame.new(x, y, z))
	local red, white = rgb(150, 46, 40), rgb(236, 236, 234)
	local H = 20
	o.p(-19, 0, 0, 112, FLOOR, 58, rgb(150, 152, 156), Mat.Concrete)
	o.p(56, 0, 0, 38, FLOOR, 58, rgb(150, 116, 84), Mat.WoodPlanks)
	local doorsAt = { -61, -33, -5, 23 }
	local south = { { 46, 7, 9.5 }, { 62, 18, 6.5, sill = 3.4, glass = true } }
	local north = { { 56, 26, 4.6, sill = 9, glass = true } }
	for _, dx in doorsAt do
		table.insert(south, { dx, 22, 17 })
		table.insert(north, { dx, 14, 4, sill = 12, glass = true })
	end
	o.wall("x", 28.4, -75, 75, H, 1.2, red, Mat.Brick, south)
	o.wall("x", -28.4, -75, 75, H, 1.2, red, Mat.Brick, north)
	o.wall("z", -74.4, -27.8, 27.8, H, 1.2, red, Mat.Brick, {})
	o.wall("z", 74.4, -27.8, 27.8, H, 1.2, red, Mat.Brick, { { 12, 18, 6, sill = 4, glass = true } })
	o.wall("z", 37, -27.8, 27.8, H, 0.9, rgb(222, 218, 210), Mat.SmoothPlastic, { { 8, 9, 9.5 } })
	o.p(0, H - 0.4, 0, 149, 0.4, 57, rgb(236, 236, 234), Mat.SmoothPlastic, nil, { CastShadow = false })
	for k, dx in doorsAt do
		o.p(dx, 14.6, 28.4, 21.8, 2.4, 0.6, rgb(206, 208, 210), Mat.Metal, "FacadeMetal")
		o.p(dx, 17, 29.2, 24, 1.4, 0.8, white, Mat.Concrete)
		o.sign(dx, 22.2, 29.4, "S", 5, 4, tostring(k), { color = white, clear = true })
		for _, s in { -9.4, 9.4 } do
			o.p(dx + s, FLOOR, 0, 0.5, 0.05, 54, rgb(250, 206, 40), Mat.SmoothPlastic, nil, B.ghost)
		end
		o.lamp(dx, H - 0.6, 8, 14, 2.4, 34, 0.9)
	end
	-- gear along the back wall
	o.solid("TurnoutRack", -60, -26, 180)
	o.solid("TurnoutRack", -44, -26, 180)
	o.solid("HoseRack", -29, -26.4, 180)
	o.solid("Workbench", -14, -25.6, 180)
	o.solid("HoseRack", 1, -26.4, 180)
	o.solid("Lockers", 16, -26.4, 180)
	o.prop("WallLadder", -73.4, 0, -90, 9)
	o.solid("Hydrant", -71, 24, 0)
	o.pad("GearPad", -46, -19, 20, 7, rgb(255, 120, 60), { Team = "Rescue" })
	B.parked(o.model, "Engine", o.origin * CFrame.new(-61, FLOOR, 4) * CFrame.Angles(0, math.pi, 0), rgb(200, 30, 24)).Name = "DisplayEngine"
	B.parked(o.model, "Medic", o.origin * CFrame.new(23, FLOOR, 8) * CFrame.Angles(0, math.pi, 0), rgb(244, 244, 242)).Name = "DisplayMedic"
	for _, n in { "DisplayEngine", "DisplayMedic" } do
		o.model[n].Accent.Color = n == "DisplayEngine" and rgb(246, 246, 242) or rgb(232, 74, 30)
	end

	-- crew room
	o.solid("Sofa", 44, 19, -90)
	o.solid("Sofa", 56, 25.4, 0)
	o.sign(73.6, 8, 21, "W", 9, 5, "RESCUE 18\nEARLY. EVERY TIME.", { color = rgb(255, 214, 92), back = rgb(26, 20, 20), glow = 1.6 })
	o.solid("TableSet", 64, 4, 0)
	o.solid("Kitchen", 60, -26, 180)
	o.solid("Bunks", 41, -20, 90)
	o.solid("FirePole", 45, -9, 0)
	o.pad("TeamPad", 48, 12, 8, 7, rgb(255, 120, 60), { Team = "Rescue" })
	o.lamp(56, H - 0.6, 14, 14, 2.4, 32, 1)
	o.lamp(56, H - 0.6, -14, 14, 2.4, 32, 1)

	-- upper floor, hose tower and signs
	o.p(0, H, 0, 150, 12, 58, rgb(186, 60, 48), Mat.Concrete, "FacadeBrick")
	o.p(0, H + 12, 0, 152, 2.4, 60, white, Mat.Concrete)
	o.p(64, H + 14.4, 0, 20, 36, 20, rgb(186, 60, 48), Mat.Concrete, "FacadeBrick")
	o.p(64, H + 50.4, 0, 22, 2.4, 22, white, Mat.Concrete)
	o.sign(-19, H + 9.4, 29.6, "S", 80, 7, "RESCUE 18  FIRE + MEDICAL", { color = rgb(255, 214, 92), back = rgb(60, 18, 16), far = 900 })
	o.sign(64, H + 40, 10.6, "S", 16, 16, "18", { color = white, clear = true, far = 900 })
	return o
end

-- ------------------------------------------------------------ hospital

function In.hospital(parent, x, y, z)
	local o = room(parent, "MercyHospital", CFrame.new(x, y, z))
	local white, teal, soft = rgb(240, 242, 242), rgb(36, 142, 132), rgb(224, 236, 236)
	local H = 12
	o.p(-36, 0, 0, 72, 24, 84, white, Mat.Concrete, "FacadeOffice")
	o.p(36, H, 0, 72, 12, 84, white, Mat.Concrete, "FacadeOffice")
	o.p(0, 24, 0, 146, 2, 86, teal, Mat.SmoothPlastic)
	o.p(-24, 26, 0, 84, 60, 60, white, Mat.Concrete, "FacadeOffice")
	o.p(-24, 86, 0, 86, 2.4, 62, teal, Mat.SmoothPlastic)
	o.sign(-24, 79, 30.4, "S", 60, 9, "MERCY HOSPITAL", { color = rgb(190, 255, 240), back = rgb(16, 60, 58), far = 1400, glow = 2.6 })
	o.sign(46, 34, 0, "S", 14, 14, "H", { color = rgb(255, 255, 255), back = rgb(28, 88, 178), far = 900 })

	o.p(36, 0, 0, 72, FLOOR, 84, rgb(206, 220, 222), Mat.SmoothPlastic, nil, { Reflectance = 0.05 })
	o.p(36, FLOOR, 24, 70, 0.04, 1.2, teal, Mat.SmoothPlastic, nil, B.ghost)
	o.wall("x", 41.4, 0, 72, H, 1.2, white, Mat.Concrete, { { 34, 18, 10 }, { 12, 16, 7, sill = 2.4, glass = true }, { 58, 18, 7, sill = 2.4, glass = true } })
	o.wall("x", -41.4, 0, 72, H, 1.2, white, Mat.Concrete, { { 24, 36, 3, sill = 7.4, glass = true } })
	o.wall("z", 71.4, -40.8, 40.8, H, 1.2, white, Mat.Concrete, { { 24, 22, 5.6, sill = 3.4, glass = true }, { -8, 18, 3, sill = 7.4, glass = true } })
	o.wall("x", 6, 0, 70.8, H, 0.8, soft, Mat.SmoothPlastic, { { 12, 10, 9.4 }, { 60, 10, 9.4 }, { 36, 22, 4.6, sill = 4, glass = true } })
	o.wall("z", 50, -40.8, -12, H, 0.8, soft, Mat.SmoothPlastic, { { -18, 8, 9.4 } })
	o.wall("x", -12, 50, 70.8, H, 0.8, soft, Mat.SmoothPlastic, { { 60, 14, 4.6, sill = 4, glass = true } })
	o.p(36, H - 0.4, 0, 71, 0.4, 83, rgb(244, 248, 248), Mat.SmoothPlastic, nil, { CastShadow = false })

	-- waiting room
	o.solid("DeskHospital", 36, 12.4, 180)
	o.solid("WaitSeats", 5, 30, -90)
	o.solid("WaitSeats", 5, 18, -90)
	o.solid("WaitSeats", 66.6, 30, 90)
	o.solid("Vending", 67, 14, 90)
	o.solid("Plant", 20, 37.6, 0)
	o.solid("Plant", 48, 37.6, 0)
	o.sign(36, 9.8, 6.7, "S", 20, 2, "CHECK IN HERE", { color = rgb(255, 255, 255), back = teal })
	o.pad("TeamPad", 34, 22, 9, 7, rgb(255, 120, 60), { Team = "Rescue" })
	for _, lx in { 16, 54 } do
		o.lamp(lx, H - 0.6, 24, 12, 3, 32, 1.1, rgb(240, 250, 255))
	end

	-- ward
	for k = 0, 3 do
		local bx = 7 + k * 12
		o.solid("HospBed", bx, -35.4, 180)
		if k > 0 then
			o.prop("Curtain", bx - 6, -35.6, 0)
		end
		o.spot("ward", bx, -26, 180, 1, "Mercy Hospital")
	end
	o.solid("MedCabinet", 2.4, -10, -90)
	o.solid("MedCabinet", 2.4, -1, -90)
	o.lamp(14, H - 0.6, -20, 12, 3, 32, 1.1, rgb(240, 250, 255))
	o.lamp(38, H - 0.6, -20, 12, 3, 32, 1.1, rgb(240, 250, 255))
	-- operating room
	o.solid("HospBed", 60, -28, 180)
	o.prop("OpLamp", 58, -27, 0, FLOOR - 1.6)
	o.solid("MedCabinet", 60, -39.6, 180)
	o.sign(49.4, 10.4, -18, "W", 8, 1.6, "SURGERY", { color = rgb(255, 255, 255), back = teal })
	o.lamp(60, H - 0.6, -26, 8, 3, 24, 1.3, rgb(255, 252, 240))

	-- ambulance canopy
	o.p(34, 13, 58, 60, 1.6, 34, teal, Mat.SmoothPlastic)
	for _, px in { 8, 60 } do
		o.p(px, 0, 72, 2, 13, 2, white, Mat.Concrete)
	end
	o.sign(34, 13.8, 75.4, "S", 40, 3.6, "EMERGENCY", { color = rgb(255, 255, 255), back = rgb(206, 44, 36), glow = 2.4, far = 700 })
	o.lamp(34, 12.8, 58, 20, 2, 34, 0.9)
	return o
end

-- ------------------------------------------------------------ gun shop

function In.loadout(parent, x, y, z)
	local o = room(parent, "TheLoadout", CFrame.new(x, y, z))
	local coal, amber, warm = rgb(62, 64, 72), rgb(255, 150, 40), rgb(196, 176, 150)
	local H = 15
	o.p(0, 0, 0, 48, FLOOR, 72, rgb(104, 82, 62), Mat.WoodPlanks)
	o.p(0, FLOOR, -17, 46, 0.04, 36, rgb(120, 122, 126), Mat.Concrete, nil, B.ghost)
	o.wall("x", 35.4, -24, 24, H, 1.2, coal, Mat.Concrete, { { 0, 10, 10 }, { -14.6, 13, 7, sill = 2.6, glass = true }, { 14.6, 13, 7, sill = 2.6, glass = true } })
	o.wall("x", -35.4, -24, 24, H, 1.2, coal, Mat.Concrete, {})
	o.wall("z", -23.4, -34.8, 34.8, H, 1.2, coal, Mat.Concrete, { { 20, 18, 6, sill = 3.6, glass = true } })
	o.wall("z", 23.4, -34.8, 34.8, H, 1.2, coal, Mat.Concrete, {})
	o.wall("x", 1, -22.8, 22.8, H, 0.8, warm, Mat.WoodPlanks, { { -18.6, 7, 9.5 } })
	o.p(0, H - 0.4, 0, 47, 0.4, 71, rgb(70, 72, 80), Mat.SmoothPlastic, nil, { CastShadow = false })
	o.p(0, H, 0, 50, 2, 74, rgb(40, 42, 48), Mat.Concrete)
	for _, s in { -1, 1 } do
		o.p(0, H + 2, s * 36.4, 50, 2.2, 1.2, rgb(40, 42, 48), Mat.Concrete)
		o.p(s * 24.4, H + 2, 0, 1.2, 2.2, 72, rgb(40, 42, 48), Mat.Concrete)
	end
	B.neon(o.model, o.origin * CFrame.new(0, 11.4, 36.3), V3(48, 0.4, 0.3), amber)
	B.neon(o.model, o.origin * CFrame.new(-24.3, 11.4, 0), V3(0.3, 0.4, 72), amber)
	o.sign(0, H + 6.6, 36, "S", 42, 8, "THE LOADOUT", { color = amber, back = rgb(24, 24, 28), glow = 2.8, far = 1000 })
	o.sign(-24, H + 6.6, 6, "W", 42, 8, "THE LOADOUT", { color = amber, back = rgb(24, 24, 28), glow = 2.8, far = 1000 })

	-- shop floor
	o.prop("GunWall", 4.4, 1.9, 180, FLOOR + 0.6)
	o.solid("GlassCounter", -4, 9, 180)
	o.solid("GlassCounter", 8.4, 9, 180)
	o.prop("Register", 14, 9.4, 180, FLOOR + 3.9)
	o.solid("AmmoShelf", 21.6, 28, 90)
	o.solid("AmmoShelf", 21.6, 19, 90)
	o.solid("VestRack", -21.8, 30, -90)
	o.solid("Plant", 20.6, 32.6, 0)
	o.pad("GunPad", 2, 15.6, 16, 6, amber)
	o.lamp(-8, H - 0.6, 20, 8, 3, 30, 1.1, rgb(255, 232, 200))
	o.lamp(10, H - 0.6, 20, 8, 3, 30, 1.1, rgb(255, 232, 200))

	-- practice range
	for k = 0, 3 do
		local lx = -16 + k * 10.6
		local t = o.solid("Target", lx, -32.6, 180)
		t.Name = "Target"
		CollectionService:AddTag(t, "PracticeTarget")
		o.p(lx, FLOOR, -9, 8, 3.2, 1.4, rgb(70, 72, 80), Mat.SmoothPlastic)
		if k > 0 then
			o.p(lx - 5.3, FLOOR, -9, 0.4, 8, 7, rgb(88, 92, 102), Mat.SmoothPlastic)
		end
		o.lamp(lx, H - 0.6, -28, 4, 1.4, 18, 1.2)
	end
	o.lamp(0, H - 0.6, -7, 20, 2, 28, 0.8)
	o.sign(-18.6, 11.6, 1.5, "S", 7, 1.8, "RANGE", { color = amber, back = rgb(24, 24, 28) })
	return o
end

return In
