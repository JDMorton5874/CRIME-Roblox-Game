--[[
	Parking: where a car has to go. A box on the ground with arrows that run into it, a frame of light around the gate, one
	sign that says what to do next, and the moment you stop in it: the gate rolls down behind you and nobody saw a thing.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local Bays = require(Shared.Bays)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Cut = require(script.Parent.Cut)
local Gps = require(script.Parent.Gps)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local C = Ui.color
local Parking = {}
local FAR = 420 -- studs. From here on the box is drawn
local LANE = 9 -- arrows on the way in

local folder: Folder
local box, posts, frame, inner, lane = {}, {}, {}, {}, {}
local sign: BillboardGui
local spot: Attachment -- where the sign floats

local function part(list: { any }, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size = size or V3(1, 1, 1)
	p.Parent = folder
	table.insert(list, p)
	return p
end
-- an arrow that lies on the ground: two strokes that meet at the tip
local function arrow(list: { any })
	local pair = { part({}, V3(5.6, 0.12, 1.5)), part({}, V3(5.6, 0.12, 1.5)) }
	table.insert(list, pair)
end
local function lay(pair: any, cf: CFrame, color: Color3, clear: number, big: number)
	for s = 1, 2 do
		local sideways = s == 1 and -1 or 1
		pair[s].Size = V3(5.6 * big, 0.12, 1.5 * big)
		pair[s].CFrame = cf * CFrame.new(sideways * 2.1 * big, 0, 1.2 * big) * CFrame.Angles(0, math.rad(-sideways * 36), 0)
		pair[s].Color, pair[s].Transparency = color, clear
	end
end

-- ------------------------------------------------- which box, and why

local function broken(car: Model): boolean
	return (car:GetAttribute("Hp") or 100) < 95 or car:GetAttribute("Dents") ~= nil
end

-- What is shown right now: { at, size, gate, color, far (text outside), near (text inside) }
local function wanted(pos: Vector3): any
	local car = State.driving
	local root = car and car.PrimaryPart
	local slow = root and root.AssemblyLinearVelocity.Magnitude / Config.MPH < Bays.slow
	local g = Gps.current()
	local b = g and g.bay
	if b and Util.dist2(b.at.Position, pos) < FAR then
		local no = me:GetAttribute("DropBlocked")
		local inside = Bays.holds(b, pos)
		return {
			at = b.at, size = Bays.size, gate = b.gate, color = no and C.red or inside and rgb(255, 255, 255) or g.color,
			far = no and "SHAKE THE COPS" or b.gate and "DRIVE IN HERE" or "PARK IT HERE",
			near = no and "THE COPS ARE TOO CLOSE" or inside and not slow and "SLOW DOWN" or "STOP IN THE BOX",
		}
	end
	-- a paint shop close by, for somebody who needs one
	if not car or not (State.heat() > 0 or broken(car)) then
		return nil
	end
	local best, bd = nil, 210
	for _, zone in CollectionService:GetTagged("RespraySpot") do
		local d = Util.dist2(zone.Position, pos)
		if d < bd then
			best, bd = zone, d
		end
	end
	if not best then
		return nil
	end
	-- both ends are open: the arrows come from your side
	local at = best.CFrame * CFrame.new(0, -best.Size.Y / 2 + 0.1, 0)
	if at:PointToObjectSpace(pos).Z < 0 then
		at *= CFrame.Angles(0, math.pi, 0)
	end
	local no = State.heat() > 0 and me:GetAttribute("Seen")
	return {
		at = at, size = V3(best.Size.X - 4, 0, best.Size.Z - 4), color = no and C.red or C.pink,
		far = no and "NOT WHILE THEY SEE YOU" or State.heat() > 0 and "NEW PAINT, HEAT GONE" or "FIX IT HERE",
		near = no and "NOT WHILE THEY SEE YOU" or "STOP HERE",
	}
end

-- --------------------------------------------------------------- draw

local last = ""
local function draw(q: any, pos: Vector3)
	folder.Parent = q and workspace.CurrentCamera or nil
	sign.Enabled = q ~= nil
	if not q then
		return
	end
	local now = os.clock()
	local at: CFrame, w, l = q.at, q.size.X, q.size.Z
	local seen = at:PointToObjectSpace(pos)
	local close = math.clamp(1 - (seen.Magnitude - 40) / (FAR - 40), 0, 1)
	local beat = 0.5 + 0.5 * math.sin(now * 5)

	-- the box: a thin line all around, thick corners, a post of light on each
	for i, s in { -1, 1 } do
		box[i].Size, box[i].CFrame = V3(0.35, 0.12, l), at * CFrame.new(s * w / 2, 0.08, 0)
		box[i + 2].Size, box[i + 2].CFrame = V3(w, 0.12, 0.35), at * CFrame.new(0, 0.08, s * l / 2)
		for k, e in { -1, 1 } do
			local n = (i - 1) * 2 + k
			box[4 + n].Size, box[4 + n].CFrame = V3(1.1, 0.16, 5), at * CFrame.new(s * w / 2, 0.1, e * (l / 2 - 2))
			box[8 + n].Size, box[8 + n].CFrame = V3(5, 0.16, 1.1), at * CFrame.new(s * (w / 2 - 2), 0.1, e * l / 2)
			posts[n].Size, posts[n].CFrame = V3(0.4, 2.6 + beat * 0.5, 0.4), at * CFrame.new(s * w / 2, 1.3, e * l / 2)
			posts[n].Color, posts[n].Transparency = q.color, 0.35
		end
	end
	for i = 1, 12 do
		box[i].Color, box[i].Transparency = q.color, i > 4 and 0.05 or 0.3
	end
	box[13].Size, box[13].CFrame = V3(w, 0.05, l), at * CFrame.new(0, 0.05, 0)
	box[13].Color, box[13].Transparency = q.color, 0.88 - 0.06 * beat
	-- arrows run through it, nose first
	for i, pair in inner do
		local t = (now * 0.7 + (i - 1) / #inner) % 1
		lay(pair, at * CFrame.new(0, 0.12, l * (0.42 - 0.84 * t)), q.color, 1 - 0.75 * math.sin(t * math.pi), 0.8)
	end

	-- the way in, one light after the other
	local gate = q.gate
	local start = gate and gate.far + 27 or l / 2 + 34
	local step = (start - l / 2 - 5) / (LANE - 1)
	for i, pair in lane do
		local z = l / 2 + 5 + (i - 1) * step
		local lit = math.clamp(1 - math.abs((now * 1.5 % 1.35) - (1 - (i - 1) / (LANE - 1))) * 3.4, 0, 1)
		local passed = seen.Z < z + 4 -- behind you already
		lay(pair, at * CFrame.new(0, 0.12, z), q.color, passed and 1 or 1 - (0.22 + 0.7 * lit) * close, 1)
	end

	-- light around the gate
	for i, p in frame do
		p.Transparency = gate and 0.1 + 0.35 * beat or 1
		if gate then
			local x = i == 1 and -1 or i == 2 and 1 or 0
			p.Size = x == 0 and V3(gate.wide + 1.2, 0.6, 0.6) or V3(0.6, gate.high, 0.6)
			p.CFrame = at * CFrame.new(x * (gate.wide / 2 + 0.3), x == 0 and gate.high + 0.3 or gate.high / 2, gate.far + 0.9)
			p.Color = q.color
		end
	end

	-- one sign: over the gate while you are outside, over the box once you are in
	local out = gate ~= nil and seen.Z > gate.far - 4 or gate == nil and seen.Magnitude > 46
	local over = gate and out and at * CFrame.new(0, gate.high * 0.62, gate.far + 1.5) or at * CFrame.new(0, 8.5, 0)
	spot.WorldPosition = over.Position + V3(0, math.sin(now * 4) * 0.6, 0)
	local text = out and q.far or q.near
	if last ~= text .. q.color:ToHex() then
		last = text .. q.color:ToHex()
		sign.Plate.Text.Text = text
		sign.Plate.Text.TextColor3 = q.color
		sign.Arrow.ImageColor3 = q.color
	end
end

-- -------------------------------------------------- the gate goes down

local function rolldown(b: any, secs: number): () -> ()
	local g = b.gate
	local home = b.at * CFrame.new(0, 0, g.far - 0.8)
	local list = {}
	local door, bar = part(list), part(list)
	door.Material, door.Color, door.CastShadow = Enum.Material.CorrodedMetal, rgb(120, 124, 132), true
	door.MaterialVariant = "FacadeMetal"
	door.Material = Enum.Material.Metal
	bar.Material, bar.Color = Enum.Material.SmoothPlastic, rgb(255, 190, 40)
	for _, p in list do
		p.Parent = workspace
	end
	local t0 = os.clock()
	local conn
	local function set(k: number)
		local h = math.max(0.4, (g.high - 0.2) * k)
		-- turned on its side, so the ribs of the sheet metal run across like the slats of a shutter
		door.Size = V3(h, g.wide, 0.5)
		door.CFrame = home * CFrame.new(0, g.high - h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		bar.Size = V3(g.wide, 0.7, 0.8)
		bar.CFrame = home * CFrame.new(0, g.high - h + 0.35, 0)
	end
	set(0)
	conn = RunService.PreRender:Connect(function()
		local t = math.min((os.clock() - t0) / secs, 1)
		set(TweenService:GetValue(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
		if t >= 1 then
			conn:Disconnect()
		end
	end)
	Audio.at("shutter", home.Position + V3(0, 6, 0), 1, 1, 260)
	task.delay(secs - 0.1, Audio.at, "latch", home.Position + V3(0, 2, 0), 1, 1, 260)
	return function()
		conn:Disconnect()
		for _, p in list do
			p:Destroy()
		end
	end
end

-- The last two metres by itself: into the middle of the box, and straight
local function settle(root: BasePart, at: CFrame)
	local off = at.Position - root.Position
	local go = V3(off.X, 0, off.Z) * 2.4
	if go.Magnitude > 16 then
		go = go.Unit * 16
	end
	root.AssemblyLinearVelocity = go + V3(0, root.AssemblyLinearVelocity.Y, 0)
	local look = at:VectorToObjectSpace(root.CFrame.LookVector)
	if look.Z > 0 then
		look = -look -- backwards is fine too
	end
	root.AssemblyAngularVelocity = V3(0, math.clamp(math.atan2(look.X, -look.Z) * 3, -2, 2), 0)
end

local busy = false
local function parked(id: string)
	local root = State.driving and State.driving.PrimaryPart
	local b
	for _, q in Bays.list do
		b = q.id == id and q or b
	end
	if not root or not b or busy then
		return
	end
	busy = true
	local open = b.gate and rolldown(b, 1.15)
	local side = math.random() < 0.5 and -1 or 1
	Cut.play(Bays.scene, function(t)
		if t * Bays.scene < 1.1 then
			settle(root, b.at)
		end
		t = TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		-- low in the back of the garage, past your headlights, with the gate behind the car
		local from = (b.at * CFrame.new(side * 1.5, 3, -2)).Position
		local want = (b.at * CFrame.new(side * Util.lerp(8.6, 6, t), Util.lerp(2.4, 4.2, t), Util.lerp(-21, -18, t))).Position
		return CFrame.lookAt(Cut.room(from, want), (b.at * CFrame.new(0, 2.6, 7)).Position), Util.lerp(66, 56, t)
	end)
	if open then
		open()
	end
	busy = false
end

function Parking.start()
	folder = Instance.new("Folder")
	folder.Name = "Parking"
	for _ = 1, 13 do
		part(box)
	end
	for _ = 1, 4 do
		part(posts)
	end
	for _ = 1, 3 do
		part(frame)
		arrow(inner)
	end
	for _ = 1, LANE do
		arrow(lane)
	end
	spot = Instance.new("Attachment")
	spot.Parent = workspace.Terrain
	sign = Ui.new("BillboardGui", { Name = "ParkingSign", Adornee = spot, Size = UDim2.fromOffset(330, 104), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, ResetOnSpawn = false, Parent = me.PlayerGui })
	local plate = Ui.new("Frame", { Name = "Plate", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), Parent = sign })
	Ui.label("", 27, { Name = "Text", FontFace = Ui.title, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Parent = plate })
	Ui.icon("down", 52, { Name = "Arrow", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 44), Parent = sign })
	RunService.PreRender:Connect(function()
		local pos = State.ready and not busy and not State.opening and State.driving ~= nil and State.position()
		draw(pos and wanted(pos) or nil, pos or V3(0, 0, 0))
	end)
	Net.on("Parked", parked)
end

return Parking
