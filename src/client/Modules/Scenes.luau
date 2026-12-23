--[[
	Scenes: everything around the player that is only there to be seen.
	Fires, patients, crates on parachutes, the police helicopter, paint clouds, name tags and confetti.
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

-- text that floats over something in the world
local function floating(at: Instance, text: string, color: Color3, w: number, h: number, up: number, far: number): (BillboardGui, TextLabel)
	local g = new("BillboardGui", { Adornee = at, Size = UDim2.fromScale(w, h), StudsOffsetWorldSpace = V3(0, up, 0), MaxDistance = far, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
	local l = Ui.label(text, 20, { FontFace = Ui.head, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color, TextStrokeTransparency = 0.25, Size = UDim2.fromScale(1, 1), Parent = g })
	return g, l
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
	local tag, text = floating(root, "", C.amber, 11, 2.4, 9, 260)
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
	local tag = floating(root, utf8.char(0x1FA79) .. " HELP!", rgb(255, 255, 255), 9, 2.6, 5, 240)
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
			local g, l = floating(m.PrimaryPart, "", C.text, 16, 4.8, 8.5, 320)
			l.RichText = true
			l.Text = '<font color="#FFB020">' .. string.rep(utf8.char(0x2605), tier) .. "</font>\n" .. info.full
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
				w = { g, l, head }
				wanted[p] = w
			end
			w[2].Text = string.rep(utf8.char(0x2605), heat)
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
	crate.tag = floating(crate.box, "CRATE", C.amber, 13, 3.4, 9, 420)
	Gps.crate = { pos = at, lands = lands }
	if lands - workspace:GetServerTimeNow() > 4 then
		Hud.toast(utf8.char(0x1F4E6) .. " Crate drop over " .. area .. ". First one there keeps it.")
		Audio.play("ping")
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
		Hud.banner("CRATE OPENED", lines, rgb(150, 96, 30), "win")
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
		heliStep(dt, now)
		circleStep(now)
	end)
end

return Scenes
