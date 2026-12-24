--[[
	Scenes: everything around the player that is only there to be seen.
	Fires, patients, crates on parachutes, the supply plane, smoke, flares, sparks, the police helicopter, paint clouds,
	name tags and confetti.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Gps = require(script.Parent.Gps)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local kits = ReplicatedStorage.Assets.Kits
local Scenes = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local folder = Instance.new("Folder")
folder.Name = "LocalScenes"
folder.Parent = workspace

local function grow(...: number): NumberSequence
	local list = { ... }
	local keys = {}
	for i, v in list do
		keys[i] = NumberSequenceKeypoint.new((i - 1) / (#list - 1), v)
	end
	return NumberSequence.new(keys)
end

local function emitter(parent: Instance, o: any): ParticleEmitter
	o.Parent = parent
	return new("ParticleEmitter", o)
end

local function point(parent: BasePart, pos: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = pos
	a.Parent = parent
	return a
end

-- text that floats over something in the world, with an icon above it if you name one
local function floating(at: Instance, text: string, color: Color3, w: number, h: number, up: number, far: number, icon: string?): (BillboardGui, TextLabel)
	local pic = icon and h * 1.7 or 0
	local all = h + pic
	local g = new("BillboardGui", { Adornee = at, Size = UDim2.fromScale(w, all), StudsOffsetWorldSpace = V3(0, up + pic / 2, 0), MaxDistance = far, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
	if icon then
		Ui.icon(icon, 0, { Size = UDim2.fromScale(pic / w, pic / all), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = g })
	end
	local l = Ui.label(text, 20, { Name = "Text", FontFace = Ui.title, TextScaled = true, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color, Position = UDim2.fromScale(0, pic / all), Size = UDim2.fromScale(1, h / all), Parent = g })
	return g, l
end
-- a row of stars, as wide as it needs to be
local function starRow(g: BillboardGui, n: number, color: Color3, high: number)
	local row = g:FindFirstChild("Stars") or new("Frame", { Name = "Stars", Size = UDim2.fromScale(1, high), Parent = g }, { Ui.list(0, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	for i = 1, 5 do
		local s = row:FindFirstChild(tostring(i)) or Ui.icon("star", 0, { Name = tostring(i), Size = UDim2.fromScale(1, 1), SizeConstraint = Enum.SizeConstraint.RelativeYY, LayoutOrder = i, Parent = row })
		s.Visible, s.ImageColor3 = i <= n, color
	end
end

-- ------------------------------------------------------- fires, smoke

local function blaze(model: Model)
	local root = model.PrimaryPart or model:WaitForChild("Root", 6)
	if not root then
		return
	end
	local low, high = point(root, V3(0, 1, -4)), point(root, V3(0, 1.6, 3))
	local flames = {}
	for _, a in { low, high } do
		table.insert(flames, emitter(a, { Texture = FIRE, Rate = 46, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(7, 13), SpreadAngle = Vector2.new(24, 24), Size = grow(3.2, 4.4, 0.4), Transparency = grow(0.2, 0.3, 1), LightEmission = 0.8, RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360), Color = ColorSequence.new(rgb(255, 214, 120), rgb(255, 92, 30)) }))
	end
	local smoke = emitter(high, { Texture = SMOKE, Rate = 14, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(12, 18), SpreadAngle = Vector2.new(10, 10), Size = grow(3, 9, 17), Transparency = grow(0.35, 0.6, 1), Color = ColorSequence.new(rgb(38, 38, 42)), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360) })
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = rgb(255, 140, 50), 34, 3
	glow.Parent = high
	local roar = Audio.loop(Audio.fire, root, 170)
	local tag, text = floating(root, "", C.amber, 11, 2.2, 8, 260, "Hot")
	local function draw()
		local b = model:GetAttribute("Blaze") or 0
		local k = b / 100
		for _, f in flames do
			f.Rate = 6 + 40 * k
			f.Enabled = b > 0
		end
		glow.Enabled = b > 0
		roar.Volume = b > 0 and 0.35 + 0.5 * k or 0
		if b <= 0 then
			smoke.Color = ColorSequence.new(rgb(226, 230, 236))
			smoke.Rate = 26
			text.Text = "FIRE OUT"
			text.TextColor3 = C.good
		else
			text.Text = "FIRE " .. math.ceil(b) .. "%"
		end
	end
	draw()
	model:GetAttributeChangedSignal("Blaze"):Connect(draw)
	model.Destroying:Connect(function()
		tag:Destroy()
	end)
end

local function smoking(model: Model)
	local root = model.PrimaryPart or model:WaitForChild("Root", 6)
	if not root then
		return
	end
	local a = point(root, V3(0, 1.4, -(model:GetAttribute("Length") or 18) * 0.34))
	a.Name = "SmokePoint"
	emitter(a, { Texture = SMOKE, Rate = 11, Lifetime = NumberRange.new(1.4, 2.4), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(16, 16), Size = grow(1, 5), Transparency = grow(0.4, 1), Color = ColorSequence.new(rgb(196, 200, 206)), RotSpeed = NumberRange.new(-30, 30), Rotation = NumberRange.new(0, 360) })
end
local function stopSmoking(model: Model)
	local root = model.PrimaryPart
	local a = root and root:FindFirstChild("SmokePoint")
	if a then
		a:Destroy()
	end
end

local function patient(model: Model)
	local root = model.PrimaryPart or model:WaitForChild("HumanoidRootPart", 6)
	if not root then
		return
	end
	local tag = floating(root, "HELP!", rgb(255, 255, 255), 9, 1.7, 4.4, 240, "Medic")
	model.Destroying:Connect(function()
		tag:Destroy()
	end)
end

-- ---------------------------------------------------------- hot cars

local hotTags: { [Model]: BillboardGui } = {}
local function hotSigns()
	local team = State.team()
	for _, m in workspace.Vehicles:GetChildren() do
		if m:GetAttribute("Kind") == "hot" and not hotTags[m] and m.PrimaryPart then
			local info = Cars.get(m:GetAttribute("CarId"))
			local tier = m:GetAttribute("Tier") or 1
			local g, l = floating(m.PrimaryPart, string.upper(info.full), C.text, 16, 4.6, 8.5, 320)
			l.Size, l.Position = UDim2.fromScale(1, 0.48), UDim2.fromScale(0, 0.52)
			starRow(g, tier, C.gold, 0.5)
			hotTags[m] = g
		end
	end
	for m, g in hotTags do
		if not m.Parent then
			g:Destroy()
			hotTags[m] = nil
		else
			local only = m:GetAttribute("Only")
			g.Enabled = team == "Street" and not m:GetAttribute("BoostedBy") and (only == nil or only == me.UserId)
		end
	end
end

-- stars over other players who are wanted
local wanted: { [Player]: { any } } = {}
local function wantedSigns()
	for _, p in Players:GetPlayers() do
		local heat = p ~= me and p:GetAttribute("Heat") or 0
		local head = p.Character and p.Character:FindFirstChild("Head")
		local w = wanted[p]
		if heat > 0 and head then
			if not w or w[3] ~= head then
				if w then
					w[1]:Destroy()
				end
				local g, l = floating(head, "", C.red, 9, 2.2, 6, 380)
				l.Visible = false
				w = { g, l, head }
				wanted[p] = w
			end
			starRow(w[1], heat, C.red, 1)
		elseif w then
			w[1]:Destroy()
			wanted[p] = nil
		end
	end
end

-- ------------------------------------------------------------ crates

local crate: any = nil
local function put(name: string, scale: number?): MeshPart
	local p = kits[name]:Clone()
	p.Size *= scale or 1
	p.Parent = folder
	return p
end
local function place(p: MeshPart, cf: CFrame, scale: number?)
	p.CFrame = cf * CFrame.new(p:GetAttribute("Offset") * (scale or 1))
end

local function crateGone()
	if crate then
		for _, k in { "box", "chute", "tag", "post" } do
			if crate[k] then
				crate[k]:Destroy()
			end
		end
		crate = nil
	end
	Gps.crate = nil
end

local function crateComing(at: Vector3, lands: number, area: string)
	crateGone()
	crate = { at = at, lands = lands, spin = math.random() * 6 }
	crate.box = put("Crate", 1.25)
	crate.chute = put("Parachute", 1.25)
	crate.post = Instance.new("Part")
	crate.post.Shape = Enum.PartType.Cylinder
	crate.post.Anchored = true
	crate.post.CanCollide, crate.post.CanQuery, crate.post.CanTouch, crate.post.CastShadow = false, false, false, false
	crate.post.Material = Enum.Material.Neon
	crate.post.Color = C.amber
	crate.post.Transparency = 0.8
	crate.post.Size = V3(300, 5, 5)
	crate.post.CFrame = CFrame.new(at + V3(0, 150, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	crate.post.Parent = folder
	crate.tag = floating(crate.box, "CRATE", C.amber, 13, 2.6, 8, 420, "Parcel")
	Gps.crate = { pos = at, lands = lands }
	if lands - workspace:GetServerTimeNow() > 4 then
		Hud.toast("Crate drop over " .. area .. ". First one there keeps it.")
		Audio.play("message")
	end
end

local function crateStep(now: number)
	if not crate then
		return
	end
	local left = math.max(0, crate.lands - workspace:GetServerTimeNow())
	local sway = math.sin(now * 1.3) * 0.12 * math.min(1, left / 3)
	local cf = CFrame.new(crate.at + V3(sway * 20, left * 13, 0)) * CFrame.Angles(0, crate.spin + left * 0.2, sway)
	place(crate.box, cf, 1.25)
	if left > 0 then
		place(crate.chute, cf * CFrame.new(0, 13.5, 0), 1.25)
	elseif crate.chute then
		local c = crate.chute
		crate.chute = nil
		Ui.tween(c, { Transparency = 1, CFrame = c.CFrame * CFrame.new(5, -9, 3) }, TweenInfo.new(0.9))
		Debris:AddItem(c, 1)
		if (workspace.CurrentCamera.CFrame.Position - crate.at).Magnitude < 300 then
			Audio.at("thud", crate.at, 1, 0.8)
		end
	end
end

-- --------------------------------------------- supply plane, air drops

local planes, falling = {}, {}
local function planeComing(at: Vector3, dir: Vector3, lands: number)
	local p = put("Plane", 1.5)
	local s = Audio.loop(Audio.idle, p, 700)
	s.PlaybackSpeed, s.Volume = 1.1, 0.6
	table.insert(planes, { part = p, at = at, dir = dir, over = lands - 11 })
	table.insert(falling, { at = at, dir = dir, lands = lands, spin = math.random() * 6 })
end

local function planeStep(now: number)
	local time = workspace:GetServerTimeNow()
	for i = #planes, 1, -1 do
		local q = planes[i]
		local t = time - q.over
		if t > 9 or not q.part.Parent then
			q.part:Destroy()
			table.remove(planes, i)
		else
			local pos = q.at + V3(0, 210 + math.max(0, t) * 5, 0) + q.dir * (t * 165)
			place(q.part, CFrame.lookAt(pos, pos + q.dir) * CFrame.Angles(math.max(0, t) * 0.02, 0, math.sin(now * 0.8) * 0.04), 1.5)
		end
	end
	for i = #falling, 1, -1 do
		local q = falling[i]
		local left = q.lands - time
		if left < 11 and not q.box then
			q.box, q.chute = put("Crate", 1.15), put("Parachute", 1.25)
			q.box.Color = rgb(255, 236, 214)
		end
		if left <= 0 then
			if q.box then
				q.box:Destroy()
				local c = q.chute
				Ui.tween(c, { Transparency = 1, CFrame = c.CFrame * CFrame.new(6, -9, 3) }, TweenInfo.new(0.9))
				Debris:AddItem(c, 1)
				Audio.at("thud", q.at, 1, 0.7)
			end
			table.remove(falling, i)
		elseif q.box then
			local sway = math.sin(now * 1.4 + q.spin) * 0.13 * math.min(1, left / 3)
			-- leaves the plane at its height and speed, then hangs under the chute
			local cf = CFrame.new(q.at + V3(sway * 18, left * 19, 0)) * CFrame.Angles(0, q.spin + left * 0.2, sway)
			place(q.box, cf, 1.15)
			place(q.chute, cf * CFrame.new(0, 12.5, 0), 1.25)
		end
	end
end

-- -------------------------------------------------- smoke, flares, sparks

local function lifeLeft(p: BasePart): number
	return (p:GetAttribute("Ends") or 0) - workspace:GetServerTimeNow()
end

local function smokeCloud(p: BasePart)
	local e = emitter(point(p, V3(0, 0, 0)), { Texture = SMOKE, Rate = 46, Lifetime = NumberRange.new(3, 4.5), Speed = NumberRange.new(9, 17), SpreadAngle = Vector2.new(85, 85), Size = grow(4, 15, 21), Transparency = grow(0.15, 0.3, 1), Color = ColorSequence.new(rgb(206, 210, 216)), RotSpeed = NumberRange.new(-25, 25), Rotation = NumberRange.new(0, 360), Drag = 1.4, LightInfluence = 1 })
	Audio.at("spray", p.Position, 1.2, 0.5)
	task.delay(math.max(0, lifeLeft(p) - 2.5), function()
		e.Enabled = false
	end)
end

local function flareLit(p: BasePart)
	local a = point(p, V3(0, 0, 0))
	local red = ColorSequence.new(rgb(255, 70, 60), rgb(255, 150, 130))
	local smoke = emitter(a, { Texture = SMOKE, Rate = 16, Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(13, 18), SpreadAngle = Vector2.new(5, 5), Size = grow(1, 6, 12), Transparency = grow(0.2, 0.55, 1), Color = red, LightEmission = 0.4, RotSpeed = NumberRange.new(-25, 25), Rotation = NumberRange.new(0, 360) })
	local fire = emitter(a, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 60, Lifetime = NumberRange.new(0.2, 0.5), Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(30, 30), Size = grow(0.6, 0), Color = red, LightEmission = 1 })
	local l = new("PointLight", { Color = rgb(255, 70, 60), Range = 44, Brightness = 4, Parent = a })
	Audio.at("spray", p.Position, 1, 1.4)
	task.spawn(function()
		while p.Parent and lifeLeft(p) > 0 do
			l.Brightness = 3 + math.random() * 2
			task.wait(0.07)
		end
		smoke.Enabled, fire.Enabled, l.Enabled = false, false, false
	end)
end

-- Something with loose wires: sparks now and then, and a sign for County Works
local function sparking(p: BasePart)
	local at = p:GetAttribute("At") or p.Position
	local spot = Instance.new("Attachment")
	spot.WorldPosition = at
	spot.Parent = workspace.Terrain
	local e = emitter(spot, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(120, 120), Size = grow(0.5, 0), Color = ColorSequence.new(rgb(255, 232, 160), rgb(255, 150, 60)), Acceleration = V3(0, -50, 0), LightEmission = 1, Enabled = false, Rate = 0 })
	local tag = floating(p, "NEEDS FIXING", C.amber, 8, 1.4, 4, 300, "Mechanic")
	task.spawn(function()
		while p.Parent and CollectionService:HasTag(p, "Sparking") do
			tag.Enabled = State.team() == "Tow" and (workspace.CurrentCamera.CFrame.Position - p.Position).Magnitude > 34
			if (workspace.CurrentCamera.CFrame.Position - at).Magnitude < 260 then
				e:Emit(math.random(8, 20))
				Audio.at("zap", at, 0.35, 0.8 + math.random() * 0.5, 120)
			end
			task.wait(0.5 + math.random() * 1.6)
		end
		tag:Destroy()
		spot:Destroy()
	end)
end

local function sign(text: string, color: Color3, up: number, team: string, icon: string)
	return function(p: BasePart)
		local tag = floating(p, text, color, 10, 1.7, up, 260, icon)
		task.spawn(function()
			while p.Parent do
				tag.Enabled = State.team() == team and not p:GetAttribute("Empty") and (team ~= "Rescue" or CollectionService:HasTag(p, "Supply"))
				task.wait(0.5)
			end
			tag:Destroy()
		end)
	end
end

-- Prompts only show up for the team that can use them
local function teamPrompts()
	for _, p in CollectionService:GetTagged("TeamPrompt") do
		local want = p:GetAttribute("Team") == State.team() and State.driving == nil and 14 or 0
		if p.MaxActivationDistance ~= want then
			p.MaxActivationDistance = want
		end
	end
end

-- -------------------------------------------------------- helicopter

local helis: { [Player]: any } = {}
local function heliStep(dt: number, now: number)
	for _, p in Players:GetPlayers() do
		local heat = p:GetAttribute("Heat") or 0
		local root = p.Character and p.Character.PrimaryPart
		local h = helis[p]
		if heat >= 4 and root and (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < 900 then
			local goal = root.Position
			if not h then
				h = { pos = goal + V3(150, 160, 150), light = goal, face = V3(0, 0, -1), body = put("Helicopter"), rotor = put("Rotor") }
				h.sound = Audio.rotor(h.body)
				h.sound.Volume = 0.5
				local spot = Instance.new("Part")
				spot.Size = V3(1, 1, 1)
				spot.Transparency = 1
				spot.Anchored = true
				spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
				spot.Parent = folder
				local s = Instance.new("SpotLight")
				s.Face = Enum.NormalId.Front
				s.Angle, s.Range, s.Brightness = 46, 60, 7
				s.Color = rgb(236, 244, 255)
				s.Parent = spot
				h.spot = spot
				local a0, a1 = point(h.body, V3(0, -4, -6)), point(spot, V3(0, 0, -44))
				local b = Instance.new("Beam")
				b.Attachment0, b.Attachment1 = a0, a1
				b.Width0, b.Width1 = 1.4, 30
				b.FaceCamera, b.LightEmission, b.LightInfluence = true, 1, 0
				b.Color = ColorSequence.new(rgb(226, 238, 255))
				b.Transparency = NumberSequence.new(0.7, 0.96)
				b.Segments = 1
				b.Parent = h.body
				helis[p] = h
			end
			local vel = Util.flat(root.AssemblyLinearVelocity)
			local want = goal + vel * 0.35 + V3(math.cos(now * 0.35) * 22, 74 + math.sin(now * 1.1) * 3, math.sin(now * 0.35) * 22)
			local k = 1 - math.exp(-dt * 1.7)
			local old = h.pos
			h.pos = h.pos:Lerp(want, k)
			h.light = h.light:Lerp(goal, 1 - math.exp(-dt * 3.2))
			local move = Util.flat(h.pos - old) / math.max(dt, 0.001)
			if move.Magnitude > 8 then
				h.face = h.face:Lerp(move.Unit, math.min(1, dt * 2.4))
			end
			local face = Util.flat(h.face)
			face = face.Magnitude > 0.05 and face.Unit or V3(0, 0, -1)
			local cf = CFrame.lookAt(h.pos, h.pos + face) * CFrame.Angles(-math.min(move.Magnitude, 160) / 160 * 0.32, 0, 0)
			place(h.body, cf)
			place(h.rotor, cf * CFrame.new(0, 11, -1.6) * CFrame.Angles(0, now * 26, 0))
			local from = h.light + (h.pos - h.light).Unit * 44
			h.spot.CFrame = CFrame.lookAt(from, h.light)
		elseif h then
			for _, k in { "body", "rotor", "spot" } do
				h[k]:Destroy()
			end
			helis[p] = nil
		end
	end
end

-- ----------------------------------------------------------- effects

local function spray(pos: Vector3)
	for i = 1, 4 do
		local a = Instance.new("Attachment")
		a.WorldPosition = pos + V3(math.cos(i * 1.57) * 9, 1.5, math.sin(i * 1.57) * 9)
		a.Parent = workspace.Terrain
		local e = emitter(a, { Texture = SMOKE, Lifetime = NumberRange.new(1, 1.9), Speed = NumberRange.new(5, 11), SpreadAngle = Vector2.new(60, 60), Size = grow(2, 9), Transparency = grow(0.25, 1), Color = ColorSequence.new(Color3.fromHSV(math.random(), 0.7, 1)), RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360), Enabled = true, Rate = 34 })
		task.delay(1.5, function()
			e.Enabled = false
		end)
		Debris:AddItem(a, 4)
	end
	Audio.at("spray", pos, 1.4, 0.7)
	task.delay(0.7, Audio.at, "spray", pos, 1.4, 0.9)
end

-- paper bits over the whole screen for the good moments
function Scenes.confetti(count: number?)
	local gui = Ui.screen("Confetti", 40)
	local bits = {}
	local view = workspace.CurrentCamera.ViewportSize / Ui.scale
	for i = 1, count or 46 do
		local side = i % 2 == 0 and 1 or -1
		local f = new("Frame", { BackgroundColor3 = Color3.fromHSV(math.random(), 0.7, 1), Size = UDim2.fromOffset(math.random(8, 15), math.random(5, 10)), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
		bits[i] = { f = f, x = side > 0 and 0 or view.X, y = view.Y * 0.72, vx = side * math.random(260, 900), vy = -math.random(500, 1000), r = math.random(0, 360), vr = math.random(-500, 500) }
	end
	local t = 0
	local conn
	conn = RunService.PreRender:Connect(function(dt)
		t += dt
		for _, b in bits do
			b.vy += 1150 * dt
			b.vx *= 1 - 0.9 * dt
			b.x += b.vx * dt
			b.y += b.vy * dt
			b.r += b.vr * dt
			b.f.Position = UDim2.fromOffset(b.x, b.y)
			b.f.Rotation = b.r
		end
		if t > 2.6 then
			conn:Disconnect()
			gui:Destroy()
		end
	end)
end

-- the circle around you: a cop inside it is catching you
local circle: { BasePart } = {}
local function circleStep(now: number)
	local pos = State.heat() > 0 and State.position() or nil
	if pos and #circle == 0 then
		for i = 1, 32 do
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
			p.Material = Enum.Material.Neon
			p.Size = V3(3.2, 0.12, 0.5)
			p.Parent = folder
			circle[i] = p
		end
	end
	local close = me:GetAttribute("Close")
	for i, p in circle do
		if pos then
			local a = i / #circle * math.pi * 2 + now * 0.3
			p.CFrame = CFrame.new(pos.X, pos.Y - 1.5, pos.Z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -Config.BustRange)
			p.Color = close and C.red or C.text
			p.Transparency = close and 0.15 or 0.7
		elseif p.Transparency < 1 then
			p.Transparency = 1
		end
	end
end

local function tagged(name: string, fn: (any) -> ())
	for _, o in CollectionService:GetTagged(name) do
		task.spawn(fn, o)
	end
	CollectionService:GetInstanceAddedSignal(name):Connect(fn)
end

function Scenes.start()
	tagged("Blaze", blaze)
	tagged("Smoking", smoking)
	CollectionService:GetInstanceRemovedSignal("Smoking"):Connect(stopSmoking)
	tagged("Patient", patient)
	tagged("SmokeCloud", smokeCloud)
	tagged("FlareLit", flareLit)
	tagged("Sparking", sparking)
	tagged("Supply", sign("SUPPLIES", C.good, 6, "Rescue", "Parcel"))
	tagged("AtmSpot", sign("ATM", C.good, 4, "Street", "Atm"))
	Net.on("Plane", planeComing)
	Net.on("Pop", function(pos)
		Audio.at("boom", pos, 0.6, 2.4)
		Audio.at("spray", pos, 0.8, 1.6)
	end)
	Net.on("Shove", function(push)
		local root = me.Character and me.Character.PrimaryPart
		if root then
			root.AssemblyLinearVelocity = push
		end
	end)
	Net.on("Alarm", function(pos)
		for i = 0, 11 do
			task.delay(i * 0.45, Audio.at, "ping", pos, 2.2, i % 2 == 0 and 0.75 or 0.6, 420)
		end
	end)
	-- other people's car radios can be turned off
	tagged("Radio", function(s: Sound)
		local full = s.Volume
		task.spawn(function()
			while s.Parent do
				local mine = State.driving and s:IsDescendantOf(State.driving)
				s.Volume = (mine or State.setting("radios", true)) and full or 0
				task.wait(0.5)
			end
		end)
	end)
	Net.on("Spray", spray)
	Net.on("Crate", crateComing)
	Net.on("CrateGone", crateGone)
	Net.on("CrateOpen", function(cash, print)
		local lines = { Util.short(cash) }
		if print then
			table.insert(lines, Cars.get(print).name .. " blueprint found")
		end
		Hud.banner("CRATE OPENED", lines, C.amber, "win", "Parcel")
	end)
	for _, n in { "Delivered", "LevelUp", "NewCar" } do
		Net.on(n, function()
			Scenes.confetti()
		end)
	end
	task.spawn(function()
		while true do
			task.wait(0.4)
			local ok, err = pcall(function()
				hotSigns()
				wantedSigns()
				teamPrompts()
			end)
			if not ok then
				warn("[Scenes]", err)
				task.wait(3)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		if wanted[p] then
			wanted[p][1]:Destroy()
			wanted[p] = nil
		end
		if helis[p] then
			for _, k in { "body", "rotor", "spot" } do
				helis[p][k]:Destroy()
			end
			helis[p] = nil
		end
	end)
	RunService.PreRender:Connect(function(dt)
		local now = os.clock()
		crateStep(now)
		planeStep(now)
		heliStep(dt, now)
		circleStep(now)
	end)
end

return Scenes
