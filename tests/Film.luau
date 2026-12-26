--[[
	Film: the camera work for videos of the game. Runs only in a playtest, inside the game's own scripts:
		_G.B("film s1 s4 s10")
	Everything on the picture follows one clock and is set right before the frame is drawn, so nothing shakes. The car is
	never anchored: its wheels turn with its speed. Drive.calm says every frame that a jump to a new place is no crash.
	The picture is filmed on its side: the long side of the Studio window becomes the height of a vertical video.
	A magenta frame between two shots shows the editor where to cut.
]]
local AssetService = game:GetService("AssetService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local me = Players.LocalPlayer
local Modules = me:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("Modules")
local Drive = require(Modules.Drive)
local State = require(Modules.State)

local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local Film = { shots = {}, before = {}, expo = 0.7 }
local S, B = Film.shots, Film.before
local Y = 2.407 -- how high the middle of the car is over a road at height 0
local MID = -1196 -- the middle line of the Palm Strip. Lamp posts stand on it
local X = -1182 -- the lane next to it, where nothing is in the way
local ghost: any = nil
local shine = 0

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function rgb(r, g, b, k): Color3
	return Color3.fromRGB(math.min(r * k, 255), math.min(g * k, 255), math.min(b * k, 255))
end

-- --------------------------------------------------------- the ghost girl

local ORDER = { "Root", "Waist", "Neck", "LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist" }
local sad = { Neck = A(rad(-14), 0, rad(5)), LeftShoulder = A(rad(12), 0, rad(-10)), RightShoulder = A(rad(12), 0, rad(10)), LeftElbow = A(rad(22), 0, 0), RightElbow = A(rad(22), 0, 0) }
local function pose(o: any): any
	local p = table.clone(sad)
	for k, v in o do
		p[k] = v
	end
	return p
end

local function dress(v, u, t)
	local a = u * math.pi * 2
	local r = 0.62 + 0.95 * v ^ 1.25
	local fold = math.sin(a * 9 + 0.6) * 0.1 * v + math.sin(a * 5 - 1) * 0.08 * v
	local blow = v * v * 0.35
	return V3(math.cos(a) * (r * 0.98 + fold) + math.sin(t * 1.3 + v * 2.4) * blow, 0.1 - v * 3.7 + math.sin(a * 4 + t * 1.6) * 0.12 * v, math.sin(a) * (r * 0.82 + fold) + math.cos(t * 0.9 + v * 2) * blow + blow * 1.2)
end
local function hair(v, u, t)
	local open = rad(1 + 44 * smooth((v - 0.2) / 0.14)) -- the gap for the face
	local a = -math.pi / 2 + open + u * (math.pi * 2 - open * 2)
	local R, e = 0.8, rad(96)
	if v < 0.36 then
		e *= v / 0.36
		return V3(math.cos(a) * math.sin(e) * R, math.cos(e) * R + 0.05, math.sin(a) * math.sin(e) * R + 0.03)
	end
	local k = (v - 0.36) / 0.64
	local r = R * (1 + 0.08 * math.sin(k * 3)) * (1 - 0.16 * k) + math.sin(a * 11) * 0.05 * k
	local sway = k * k * 0.42
	return V3(math.cos(a) * r + math.sin(t * 1.5 + k * 3) * sway * 0.5, math.cos(e) * R + 0.05 - k * 2.7 + math.sin(a * 7) * 0.16 * k, math.sin(a) * r * 0.94 + 0.03 + sway * (0.7 + 0.3 * math.sin(t * 1.1 + k * 2)))
end

local function buildGhost()
	local rig = ReplicatedStorage.Assets.Police.Woman:Clone()
	rig.Name = "GhostGirl"
	rig:FindFirstChildOfClass("Humanoid"):Destroy()
	local G: any = { rig = rig, joints = {}, parts = {}, face = {} }
	for _, d in rig:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			G.joints[d.Name] = { a = d.Attachment0.Parent, b = d.Attachment1.Parent, c0 = d.Attachment0.CFrame, c1 = d.Attachment1.CFrame:Inverse() }
		end
	end
	for _, d in rig:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow, d.Material = true, false, false, false, false, Enum.Material.SmoothPlastic
			if d.Name:find("Leg") or d.Name:find("Foot") or d.Name == "LowerTorso" or d.Name == "Head" or d.Name == "HumanoidRootPart" then
				d.Transparency = 1
			else
				table.insert(G.parts, d)
			end
		end
	end
	for _, d in rig.Head:GetDescendants() do
		if d:IsA("Decal") or d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	local function cloth(name, rows, cols, f, closed, both)
		local em = AssetService:CreateEditableMesh()
		local id = {}
		for i = 1, rows do
			id[i] = {}
			for k = 1, cols do
				id[i][k] = em:AddVertex(f((i - 1) / (rows - 1), (k - 1) / (closed and cols or cols - 1), 0))
			end
		end
		for i = 1, rows - 1 do
			for k = 1, closed and cols or cols - 1 do
				local n = k % cols + 1
				em:AddTriangle(id[i][k], id[i + 1][k], id[i + 1][n])
				em:AddTriangle(id[i][k], id[i + 1][n], id[i][n])
			end
		end
		local p = AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = name, true, false, false, false, false
		p.Material, p.DoubleSided = Enum.Material.SmoothPlastic, both
		p.Parent = rig
		table.insert(G.parts, p)
		return { mesh = em, part = p, id = id, rows = rows, cols = cols, f = f, closed = closed }
	end
	G.dress = cloth("Dress", 12, 40, dress, true, false)
	G.hair = cloth("Hair", 20, 36, hair, false, false)
	local function bit(name, size, off, color)
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Size, p.Color = name, Enum.PartType.Block, size, color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Material = true, false, false, false, false, Enum.Material.SmoothPlastic
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		p.Parent = rig
		table.insert(G.face, { p, off })
		return p
	end
	local ink, white = Color3.fromRGB(16, 18, 40), Color3.new(1, 1, 1)
	table.insert(G.parts, bit("Skull", V3(1.36, 1.34, 1.32), CF(), white))
	G.eyes = {
		bit("EyeL", V3(0.2, 0.38, 0.12), CF(-0.21, 0.03, -0.625), ink), bit("EyeR", V3(0.2, 0.38, 0.12), CF(0.21, 0.03, -0.625), ink), bit("Mouth", V3(0.2, 0.07, 0.08), CF(0, -0.3, -0.625), ink),
		bit("GlintL", V3(0.05, 0.08, 0.05), CF(-0.18, 0.12, -0.69), white), bit("GlintR", V3(0.05, 0.08, 0.05), CF(0.24, 0.12, -0.69), white),
	}
	G.light = Instance.new("PointLight")
	G.light.Color, G.light.Range = Color3.fromRGB(150, 190, 255), 20
	G.light.Parent = rig.HumanoidRootPart
	rig.Parent = workspace
	return G
end

local function put(c, cf, t)
	for i = 1, c.rows do
		for k = 1, c.cols do
			c.mesh:SetPosition(c.id[i][k], c.f((i - 1) / (c.rows - 1), (k - 1) / (c.closed and c.cols or c.cols - 1), t))
		end
	end
	c.part.CFrame = cf
end
-- cf: where the middle of her body is. clear: 0 solid, 1 gone. behind: the camera looks at her back
local function she(cf: CFrame, t: number, p: any?, clear: number?, behind: boolean?)
	local rig = ghost.rig
	rig.HumanoidRootPart.CFrame = cf
	for _, n in ORDER do
		local j = ghost.joints[n]
		if j then
			j.b.CFrame = j.a.CFrame * j.c0 * ((p or sad)[n] or CFrame.identity) * j.c1
		end
	end
	put(ghost.dress, rig.LowerTorso.CFrame, t)
	put(ghost.hair, rig.Head.CFrame, t)
	ghost.hair.part.DoubleSided = behind == true
	for _, f in ghost.face do
		f[1].CFrame = rig.Head.CFrame * f[2]
	end
	local T = clear or 0.12
	for _, d in ghost.parts do
		d.Transparency = T
	end
	for _, d in ghost.eyes do
		d.Transparency = math.clamp(T * 1.1 - 0.13, 0, 1)
	end
	ghost.light.Brightness = shine * (1 - T)
end
local function away()
	she(CF(0, -200, 0), 0)
end
local function tone(k: number, light: number?)
	for _, d in ghost.parts do
		d.Color = d.Name == "Hair" and rgb(128, 150, 226, k) or (d.Name == "Skull" or d.Name:find("Hand") or d.Name:find("LowerArm")) and rgb(222, 232, 255, k) or rgb(186, 202, 246, k)
	end
	shine = light or 0
end

-- --------------------------------------------------------------- the set

local function gone(d: Instance)
	if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
		(d :: any).Transparency = 1
	elseif d:IsA("BillboardGui") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Light") or d:IsA("SurfaceGui") or d:IsA("Highlight") then
		(d :: any).Enabled = false
	end
end
-- signs, rings and arrows of the game are not in the film
local function wipe()
	for _, x in workspace:GetChildren() do
		if x.Name == "EventRing" or x.Name == "MissionMarker" then
			gone(x)
			for _, d in x:GetDescendants() do
				gone(d)
			end
		end
	end
	for _, d in workspace.CurrentCamera:GetDescendants() do
		gone(d)
	end
end
local function hush()
	for _, d in me.PlayerGui:GetDescendants() do
		if d:IsA("BillboardGui") then
			d.Enabled = false
		end
	end
	for _, d in workspace.RaceStarts:GetDescendants() do
		gone(d)
	end
	for _, g in me.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Name ~= "Flash" and g.Name ~= "Bot" then
			g.Enabled = false
		end
	end
end

local function car(): Model?
	return State.driving
end
-- Puts the car on its way
local function place(cf: CFrame, speed: number)
	local m = car()
	local r = m and m.PrimaryPart
	if r then
		for _, n in { "BodyBox", "RoofBox" } do
			local b = m:FindFirstChild(n)
			if b then
				b.CanCollide = false
			end
		end
		r.CFrame = cf
		r.AssemblyLinearVelocity = cf.LookVector * speed
		r.AssemblyAngularVelocity = Vector3.zero
		Drive.calm(1)
	end
end
local function release()
	local m = car()
	if m and m.PrimaryPart then
		Drive.calm(3)
		m.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	end
end
-- light in the cabin and clear glass, so the driver can be seen
local function cabin(on: boolean)
	local m = car() :: any
	if not m then
		return
	end
	local r = m.PrimaryPart
	local a = r:FindFirstChild("FilmLight")
	if not a then
		a = Instance.new("Attachment")
		a.Name, a.Position = "FilmLight", V3(-0.6, 1.9, -2.2)
		a.Parent = r
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = Color3.fromRGB(150, 235, 190), 9, 1.6
		l.Parent = a
	end
	a.PointLight.Enabled = on
	m.Visual.Glass.Transparency = on and 0.86 or 0.34
end

local function look(from: Vector3, at: Vector3, fov: number)
	local c = workspace.CurrentCamera
	c.CameraType, c.FieldOfView = Enum.CameraType.Scriptable, fov
	c.CFrame = CFrame.lookAt(from, at) * A(0, 0, rad(90))
end
local function blur(dist: number?, r: number?, far: number?)
	local d = Lighting:FindFirstChild("FilmBlur") or Instance.new("DepthOfFieldEffect")
	d.Name, d.Enabled, d.Parent = "FilmBlur", dist ~= nil, Lighting
	if dist then
		d.FocusDistance, d.InFocusRadius, d.FarIntensity, d.NearIntensity = dist, r, far, 0
	end
end

local flash: Frame
local function mark()
	flash.Visible = true
	task.wait(0.15)
	flash.Visible = false
end
-- fn(k 0 to 1, t seconds) sets everything, right before the frame is drawn
local function film(secs: number, fn: (number, number) -> ())
	Drive.photo = true
	local t0 = os.clock()
	RunService:BindToRenderStep("Film", Enum.RenderPriority.Last.Value, function()
		local t = os.clock() - t0
		wipe()
		Lighting.ExposureCompensation = Film.expo
		fn(math.clamp(t / secs, 0, 1), t)
	end)
	task.wait(secs)
	RunService:UnbindFromRenderStep("Film")
end

local cops: { Model } = {}
-- copies of a real cruiser, lights and all
local function cruisers(): boolean
	if #cops > 0 then
		return true
	end
	for _, m in workspace.Npc:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Role") == "cop" and m.PrimaryPart and #m:GetDescendants() > 60 then
			for i = 1, 3 do
				local c = m:Clone()
				c.Name = "FilmCop"
				for _, d in c:GetDescendants() do
					if d:IsA("Constraint") then
						d:Destroy()
					elseif d:IsA("BasePart") then
						d.CanCollide, d.CanQuery = false, false
					end
				end
				c.PrimaryPart.Anchored = true
				c:PivotTo(CF(i * 14, -300, 0))
				c.Parent = workspace.Loose
				cops[i] = c
			end
			return true
		end
	end
	return false
end

local function foot(x: number, z: number, yaw: number): (BasePart, Humanoid)
	local c = me.Character
	local h, r = c.Humanoid, c.HumanoidRootPart
	r.CFrame = CF(x, 2.8 + h.HipHeight + r.Size.Y / 2 + 0.05, z) * A(0, rad(yaw), 0)
	r.AssemblyLinearVelocity = Vector3.zero
	return r, h
end

-- --------------------------------------------------------------- the shots

function S.s1() -- she stands in the headlights
	local zg = 43
	Film.expo = 0.55
	tone(0.42)
	film(3.6, function(k, t)
		place(CF(MID, Y, zg + 62 - 5 * t), 5)
		local lift = smooth((t - 0.5) / 1.2)
		she(CF(MID + 0.2, Y + 2.7 + math.sin(t * 1.7) * 0.14, zg) * A(0, math.pi - rad(14) * (1 - k), 0), t + 3, pose({ Neck = A(rad(-24 + 27 * lift), 0, rad(8 - 6 * lift)) }))
		look(V3(MID - 2.2 + 1.2 * k, 4.9, zg + 13 - 6.6 * k), V3(MID + 0.2, Y + 3 + 0.5 * k, zg), 54)
	end)
end

function S.s2() -- him behind the wheel
	cabin(true)
	Film.expo = 0.7
	film(3.6, function(k, t)
		local c = CF(X, Y, 20 - 66 * t)
		place(c, 66)
		away()
		look((c * CF(-4.4 + 1.6 * k, 3.7, -11.2 + 1.2 * k)).Position, (c * CF(-1.4, 2.6, 0.6)).Position, 21 - 2.5 * k)
	end)
	cabin(false)
end

local fly = { Neck = A(rad(34), rad(20), 0), LeftShoulder = A(rad(150), 0, rad(-14)), RightShoulder = A(rad(-25), 0, rad(16)), RightElbow = A(rad(20), 0, 0) }
function S.s3() -- she flies next to the car
	Film.expo = 0.95
	tone(0.85, 0.14)
	film(3.8, function(k, t)
		local c = CF(X, Y, 190 - 70 * t)
		place(c, 70)
		she(c * CF(6.2 + math.sin(t * 1.6) * 0.4, 3 + math.sin(t * 2.1) * 0.35, 1.5) * A(rad(-58), 0, 0) * A(0, rad(18), 0), t * 2.2, fly)
		look((c * CF(20 - 2 * k, 2.6, -5 + 8 * k)).Position, (c * CF(2, 3.6, 2.2)).Position, 56)
	end)
end

function S.s4() -- three cruisers behind
	local v = 92
	cabin(true)
	Film.expo = 0.6
	film(3.8, function(k, t)
		local z = 150 - v * t
		local x = X + math.sin(t * 1.5) * 5
		place(CF(x, Y, z) * A(0, -math.cos(t * 1.5) * 0.08, 0), v)
		for i, c in cops do
			local r = c.PrimaryPart :: BasePart
			r.Anchored = false
			r.CFrame = CF(X + ({ -9, 2, 13 })[i] + math.sin(t * 1.3 + i * 2) * 2.5, 2.95, z + ({ 25, 33, 23 })[i] + math.sin(t * 0.9 + i) * 3) * A(0, -math.cos(t * 1.3 + i * 2) * 0.035, 0)
			r.AssemblyLinearVelocity, r.AssemblyAngularVelocity = V3(0, 0, -v), Vector3.zero
		end
		away()
		look(V3(X - 4 + 7 * k, 4.2 + 3.6 * k, z - 21 - 3 * k), V3(X * 0.35 + x * 0.65, 4, z + 6), 60)
	end)
	cabin(false)
	for i, c in cops do
		c.PrimaryPart.Anchored = true
		c:PivotTo(CF(i * 14, -300, 0))
	end
end

function S.s5() -- he drifts around her
	local C, R, w = V3(-1218, Y, -60), 17, 2.4
	Film.expo = 1.05
	tone(1, 0.35)
	local function round(t)
		local a = t * w + 0.2
		local p = C + V3(math.cos(a) * R, 0, math.sin(a) * R)
		local v = V3(-math.sin(a), 0, math.cos(a))
		place(CFrame.lookAt(p, p + v) * A(0, rad(-36), 0), 0)
		local m = car()
		if m then
			(m.PrimaryPart :: BasePart).AssemblyLinearVelocity = v * R * w
			Drive.calm(1)
		end
	end
	film(1.1, function(_, t) -- the smoke needs a moment. Nothing but sky meanwhile, the editor throws this away
		round(t - 1.1)
		look(C + V3(30, 60, 26), C + V3(30, 90, 27), 60)
	end)
	mark()
	film(3.9, function(k, t)
		round(t)
		she(CF(C + V3(0, 3.6 + math.sin(t * 1.7) * 0.25, 0)) * A(0, -t * 0.5 - 2.3, 0), t, { Neck = A(rad(12), 0, 0), LeftShoulder = A(rad(20), 0, rad(-66)), RightShoulder = A(rad(20), 0, rad(66)) })
		local b = rad(75 - 55 * k)
		look(C + V3(math.cos(b) * 33, 10 - 3 * k, math.sin(b) * 33), C + V3(0, 3.6, 0), 40)
	end)
end

function B.s6()
	foot(-1404, 116, 90)
end
function S.s6() -- the two of them in front of the wheel
	local r = me.Character.HumanoidRootPart
	Film.expo = 0.55
	tone(0.82, 0.05)
	film(3.9, function(k, t)
		local turn = smooth((t - 0.9) / 1.6)
		she(CF(-1404, r.Position.Y + 0.7 + math.sin(t * 1.6) * 0.15, 120.4) * A(0, rad(90) - rad(70) * turn, 0), t, pose({ Neck = A(rad(-4), rad(-14) * turn, 0) }), 0.12, true)
		look(V3(-1392 - 2.5 * k, 4.4, 118.2 + 1.6 * (1 - k)), V3(-1420, 14.5 - 1.5 * k, 118.2), 62)
	end)
end

function B.s7()
	foot(-1412, 114.5, 0)
end
function S.s7() -- her face
	Film.expo = 0.5
	tone(0.78)
	blur(5, 1.8, 0.9)
	film(3.6, function(k, t)
		local turn = smooth((t - 0.4) / 1.8)
		she(CF(-1392, 6.4 + math.sin(t * 1.6) * 0.08, 119) * A(0, rad(-90) + rad(75) * (1 - turn), 0), t, pose({ Neck = A(rad(-12 + 12 * turn), rad(-8 + 8 * turn), rad(6 - 3 * turn)) }), 0.08)
		look(V3(-1385.8 - 0.8 * k, 8.2, 119.8), V3(-1392, 8.3, 119), 33)
	end)
	blur()
end

function B.s8()
	foot(-1404, 112, 180)
end
function S.s8() -- he walks to her, and there is nobody
	local c = me.Character
	local r, h = c.HumanoidRootPart, c.Humanoid
	Film.expo = 0.55
	tone(0.82, 0.05)
	local a = Instance.new("Attachment")
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Color, e.LightEmission, e.LightInfluence = "rbxasset://textures/particles/sparkles_main.dds", ColorSequence.new(Color3.fromRGB(190, 215, 255)), 1, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime, e.Speed, e.SpreadAngle, e.Acceleration, e.Drag, e.Rate = NumberRange.new(1, 2.2), NumberRange.new(0.5, 3), Vector2.new(180, 180), V3(0, 1.6, 0), 1, 0
	e.Parent = a
	local done = false
	film(3.9, function(k, t)
		h:Move(V3(0, 0, t < 1.5 and 0.3 or 0))
		local go = smooth((t - 1.45) / 1)
		she(CF(-1404, r.Position.Y + 0.7 + math.sin(t * 1.6) * 0.15 + go * 0.9, 123), t, pose({ Neck = A(rad(-6), 0, 0), RightShoulder = A(rad(72 * smooth(t / 1.3)), 0, rad(6)), RightElbow = A(rad(10), 0, 0) }), 0.12 + 0.88 * go)
		if t > 1.5 and not done then
			done = true
			for i = 0, 3 do
				a.WorldPosition = V3(-1403.4, r.Position.Y - 1.6 + i * 1.1, 122.8)
				e:Emit(40)
			end
		end
		look(V3(-1391 - 1.5 * k, 4.6, 118.4 + 0.8 * k), V3(-1420, 13.5 - 1.5 * k, 118 + 1.2 * k), 62)
	end)
	h:Move(Vector3.zero)
	a:Destroy()
end

function S.s10() -- the tail lights leave, she stays behind
	Film.expo = 0.9
	tone(1, 0.22)
	film(3.9, function(k, t)
		place(CF(MID, Y, 40 - 14 * t - 11 * t * t), 14 + 22 * t)
		she(CF(MID + 0.3, Y + 2.7 + math.sin(t * 1.7) * 0.14, 57), t, pose({ Neck = A(rad(-6), 0, 0), RightShoulder = A(rad(75 * smooth(t / 1.6)), 0, rad(10)), RightElbow = A(rad(12), 0, 0) }), 0.1 + 0.85 * smooth((t - 2.2) / 1.6), true)
		look(V3(MID + 1.6, 6 + 3 * k, 67 + 6 * k), V3(MID, 4.8, 30), 54)
	end)
end

function S.s12() -- the back wheel, the glow, the road running away
	Film.expo = 0.8
	film(3.6, function(k, t)
		local c = CF(X, Y, 200 - 80 * t)
		place(c, 80)
		away()
		look((c * CF(-9.5, -0.4 + 0.5 * k, 11 - 4 * k)).Position, (c * CF(-2.5, 1.3, -3)).Position, 56)
	end)
end

function S.s13() -- she sits on the roof and looks at the sky
	Film.expo = 0.7
	tone(0.85, 0.12)
	film(3.6, function(k, t)
		local c = CF(X, Y, 20 - 52 * t)
		place(c, 52)
		she(c * CF(0.3, 5.6 + math.sin(t * 1.8) * 0.12, 1.5) * A(rad(-14), 0, 0), t * 2, { Neck = A(rad(26 - 30 * smooth((t - 0.8) / 1.2)), 0, rad(6)), LeftShoulder = A(rad(40), 0, rad(-60)), RightShoulder = A(rad(40), 0, rad(60)) })
		look((c * CF(-7 + 5 * k, 4.4, -17 + k)).Position, (c * CF(0, 5, 0)).Position, 46)
	end)
end

function S.s14() -- alone at the sea
	Film.expo = 0.8
	tone(0.85, 0.12)
	film(3.6, function(k, t)
		she(CF(-1300, 3.4 + math.sin(t * 1.5) * 0.15, -40) * A(0, rad(90) - rad(110) * smooth((t - 0.8) / 1.8), 0), t, pose({ Neck = A(rad(-6), 0, 0) }), 0.12, true)
		look(V3(-1287 - 2.5 * k, 3.6, -38 - 2 * k), V3(-1300, 5.4, -40), 56)
	end)
end

function S.s15() -- he comes out of the night, straight at you
	Film.expo = 0.7
	film(3.4, function(_, t)
		place(CF(X, Y, 170 - 70 * t), 70)
		away()
		look(V3(X - 5, 1.9, -20), V3(X - 1, 3.5, 60), 40)
	end)
end

function S.s16() -- from behind, low
	Film.expo = 0.8
	film(3.6, function(k, t)
		local x, z = X + math.sin(t * 1.4) * 5, 190 - 95 * t
		place(CF(x, Y, z) * A(0, -math.cos(t * 1.4) * 0.085, 0), 95)
		away()
		look(V3(X + 2 - 4 * k, 2.6 + 1.5 * k, z + 23 - 5 * k), V3(x, 4.2, z - 10), 60)
	end)
end

function S.s17() -- they look at each other through the side window
	cabin(true)
	Film.expo = 0.7
	tone(0.85, 0.1)
	film(3.6, function(k, t)
		local c = CF(X, Y, 60 - 45 * t)
		place(c, 45)
		she(c * CF(-6.4, 1.7 + math.sin(t * 1.8) * 0.15, 1.4) * A(0, rad(-62), 0), t * 1.5, pose({ Neck = A(rad(4), rad(-14), 0), RightShoulder = A(rad(64 * smooth((t - 0.5) / 1.2)), 0, rad(4)), RightElbow = A(rad(14), 0, 0) }))
		look((c * CF(-11.5 + k, 3.7, -7.5 + 0.5 * k)).Position, (c * CF(-3.2, 2.9, 0.6)).Position, 40)
	end)
	cabin(false)
end

-- films the shots one after the other
function Film.roll(names: { string }): string
	ghost = ghost or buildGhost()
	if not flash then
		local g = Instance.new("ScreenGui")
		g.Name, g.IgnoreGuiInset, g.DisplayOrder, g.ResetOnSpawn = "Flash", true, 999, false
		flash = Instance.new("Frame")
		flash.Size, flash.BackgroundColor3, flash.BorderSizePixel, flash.Visible = UDim2.fromScale(1, 1), Color3.fromRGB(255, 0, 255), 0, false
		flash.Parent = g
		g.Parent = me.PlayerGui
	end
	hush()
	if names[1] == "cops" then
		return tostring(cruisers())
	end
	local out = {}
	for _, n in names do
		if B[n] then
			flash.Visible = true -- whatever has to be set up happens behind the mark
			B[n]()
			task.wait(0.9)
		end
		mark()
		local m = car()
		local ok, e = pcall(S[n])
		table.insert(out, n .. (ok and "" or " " .. tostring(e)) .. (m and m:GetAttribute("Dents") and " DENTED" or ""))
	end
	mark()
	away()
	release()
	Drive.photo = nil
	return table.concat(out, ", ")
end

return Film
