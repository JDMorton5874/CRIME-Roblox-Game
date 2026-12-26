--[[
	Guns: everything you hold. Aiming, firing and the effects of it, on foot and from a car. Shields, spike strips and
	other things you put down, and the fire hose.
	On foot the crosshair is the mouse cursor and the character turns to it. In first person, in a car, on phones and with a
	controller it sits in the middle of the screen.
	This side only suggests a hit. The server decides whether it counts.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Gear = require(ReplicatedStorage.Shared.Gear)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Hud = require(script.Parent.Hud)
local Stance = require(script.Parent.Stance)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Guns = {}

local tool: Tool? = nil
local info: any = nil
local held = false
local nextShot = 0
local reloading = false
local kick = 0
local jumped = 0 -- how much of that the camera shows right now
local steady = false -- a controller holds its aim button
local lastShot = -9
local close, shoulder = 0, 0 -- how far the camera has zoomed in, and gone over the shoulder, 0 to 1
local E = {} :: any
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function ignore()
	local list: { Instance } = { workspace.CurrentCamera }
	if me.Character then
		table.insert(list, me.Character)
	end
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	if seat and seat.Parent then
		table.insert(list, seat.Parent)
	end
	params.FilterDescendantsInstances = list
end

-- ----------------------------------------------------------- effects

local tracerColor = { Taser = rgb(120, 220, 255) }
local function tracer(from: Vector3, to: Vector3, id: string)
	local len = (to - from).Magnitude
	if len < 2 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = tracerColor[id] or rgb(255, 224, 150)
	p.Size = V3(0.09, 0.09, len)
	p.CFrame = CFrame.lookAt((from + to) / 2, to)
	p.Transparency = 0.25
	p.Parent = workspace.CurrentCamera
	Ui.tween(p, { Transparency = 1 }, TweenInfo.new(id == "Taser" and 0.35 or 0.12))
	Debris:AddItem(p, 0.5)
	-- flash at the muzzle
	local f = Instance.new("Part")
	f.Shape = Enum.PartType.Ball
	f.Anchored = true
	f.CanCollide, f.CanQuery, f.CanTouch, f.CastShadow = false, false, false, false
	f.Material = Enum.Material.Neon
	f.Color = p.Color
	f.Size = V3(0.9, 0.9, 0.9)
	f.Position = from
	local l = Instance.new("PointLight")
	l.Color = p.Color
	l.Range = 14
	l.Brightness = 3
	l.Parent = f
	f.Parent = workspace.CurrentCamera
	Debris:AddItem(f, 0.05)
end

local function impact(at: Vector3)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(rgb(255, 220, 150))
	e.Lifetime = NumberRange.new(0.12, 0.3)
	e.Speed = NumberRange.new(8, 18)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.35, 0)
	e.Acceleration = V3(0, -60, 0)
	e.LightEmission = 1
	e.Enabled = false
	e.Parent = a
	e:Emit(9)
	Debris:AddItem(a, 0.6)
end

local pitch = { Pistol = 1, SMG = 1.25, Shotgun = 0.62, Rifle = 0.9, Marksman = 0.52 }
local function bang(id: string, at: Vector3, mine: boolean)
	if id == "Taser" then
		Audio.at("zap", at, 1, 1)
	else
		Audio.at("shot", at, mine and 0.8 or 1, (pitch[id] or 1) * (0.96 + math.random() * 0.08), 420)
	end
end

-- ------------------------------------------------------------ aiming

local function modelAt(inst: Instance?): (Model?, string?)
	local at = inst
	while at and at ~= workspace do
		if at.Parent == workspace:FindFirstChild("Vehicles") then
			return at :: Model, "car"
		elseif at.Parent == workspace:FindFirstChild("Npc") then
			return at :: Model, "npc"
		elseif at.Parent == workspace:FindFirstChild("Officers") then
			return at :: Model, "officer"
		elseif at:IsA("Model") and Players:GetPlayerFromCharacter(at) then
			return at, "person"
		end
		at = at.Parent
	end
	return nil, nil
end

local function enemy(p: Player): boolean
	if p == me then
		return false
	end
	local heat = p:GetAttribute("Heat") or 0
	local angry = (p:GetAttribute("Hostile") or 0) > workspace:GetServerTimeNow()
	if State.team() == "Police" then
		return p:GetAttribute("Team") ~= "Police" and (heat > 0 or angry)
	end
	return heat > 0 or angry or (p:GetAttribute("Team") == "Police" and State.heat() > 0)
end

-- Best target in front of the camera, used on phones and gamepads
local function assist(origin: Vector3, look: Vector3, cone: number): Vector3?
	local best, bd = nil, cone
	local function consider(pos: Vector3)
		local to = pos - origin
		if to.Magnitude < info.range and to.Magnitude > 1 then
			local a = math.acos(math.clamp(look:Dot(to.Unit), -1, 1))
			if a < bd then
				best, bd = pos, a
			end
		end
	end
	for _, p in Players:GetPlayers() do
		if enemy(p) and p.Character and p.Character.PrimaryPart then
			consider(p.Character.PrimaryPart.Position)
		end
	end
	for _, m in workspace.Npc:GetChildren() do
		local role = m:GetAttribute("Role")
		if m.PrimaryPart and not m:GetAttribute("Wrecked") and (role == "cop" and State.team() == "Street" and State.heat() > 0 or role == "runner" and State.team() == "Police") then
			consider(m.PrimaryPart.Position + V3(0, 0.6, 0))
		end
	end
	local officers = workspace:FindFirstChild("Officers")
	for _, m in officers and State.team() == "Street" and officers:GetChildren() or {} do
		if m.PrimaryPart and not m:GetAttribute("Limp") then
			consider(m.PrimaryPart.Position + V3(0, 0.3, 0))
		end
	end
	return best
end

local function easy(): boolean
	return Ui.isTouch() or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end
local function firstPerson(): boolean
	local camera = workspace.CurrentCamera
	return camera.CameraType == Enum.CameraType.Custom and (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.2
end
-- where the crosshair is, in pixels of the screen
local function spot(): Vector2
	if State.inside() or easy() or not UserInputService.MouseEnabled or UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		return workspace.CurrentCamera.ViewportSize / 2
	end
	return UserInputService:GetMouseLocation()
end

--[[
	What the crosshair is on: the place, and the thing there. The camera stands behind the shooter, so a lamp post or a wall
	between the two is not in the way, unless it is something to shoot at.
]]
local function aimed(): (Vector3, Instance?)
	local at = spot()
	local ray = workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y)
	local from, dir = ray.Origin, ray.Direction
	if easy() then
		local t = assist(from, dir, 0.45)
		if t then
			dir = (t - from).Unit
		end
	end
	local head = me.Character and me.Character:FindFirstChild("Head")
	local near = head and math.max((head.Position - from):Dot(dir), 0) or 0
	local reach = near + info.range
	local hit = workspace:Raycast(from, dir * reach, params)
	if hit and hit.Distance < near and head then
		local floor = hit.Normal.Y > 0.6 and hit.Position.Y < head.Position.Y - 2
		if not floor and not modelAt(hit.Instance) and not hit.Instance:HasTag("PracticeTarget") then
			hit = workspace:Raycast(from + dir * near, dir * info.range, params)
		end
	end
	return hit and hit.Position or from + dir * reach, hit and hit.Instance or nil
end

local function muzzle(): Vector3
	local h = tool and tool:FindFirstChild("Handle")
	local m = h and h:FindFirstChild("Muzzle")
	if m then
		return m.WorldPosition
	end
	local head = me.Character and me.Character:FindFirstChild("Head")
	return head and head.Position or Vector3.zero
end

local function reload()
	if reloading or not tool or not info or (tool:GetAttribute("Ammo") or 0) >= info.clip then
		return
	end
	reloading = true
	local mine = tool
	Net.send("Reload", tool:GetAttribute("Gear"))
	Audio.play("reload")
	E.ammo.Text = "RELOADING"
	task.wait(info.reload)
	if tool == mine then
		Audio.play("reload", 1, 1.3)
	end
	reloading = false
end

local function fire()
	if not tool or not info or reloading or os.clock() < nextShot or Ui.isOpen() then
		return
	end
	local char = me.Character
	local head = char and char:FindFirstChild("Head") :: BasePart
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not head or not hum or hum.Health <= 0 or me:GetAttribute("Caught") or (me:GetAttribute("Stunned") or 0) > workspace:GetServerTimeNow() then
		return
	end
	if hum.SeatPart and not info.car then
		Hud.toast("That one only works on foot.")
		nextShot = os.clock() + 1.5
		return
	end
	if (tool:GetAttribute("Ammo") or 0) <= 0 then
		task.spawn(reload)
		return
	end
	nextShot = os.clock() + 1 / info.rate
	lastShot = os.clock()
	ignore()
	local id = tool:GetAttribute("Gear")
	-- what the crosshair is on, then the same place again from the shooter's head
	local goal = aimed()
	local origin = head.Position
	local base = goal - origin
	if base.Magnitude < 0.5 then
		return
	end
	local function one(spread: number): (Vector3, Instance?)
		local a = math.rad(spread)
		local d = (CFrame.lookAt(Vector3.zero, base) * CFrame.Angles((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)).LookVector
		local r = workspace:Raycast(origin, d * info.range, params)
		return r and r.Position or origin + d * info.range, r and r.Instance or nil
	end
	local at, inst = one(info.pellets and 0 or info.spread)
	local model = modelAt(inst)
	local pellets = 1
	local mz = muzzle()
	tracer(mz, at, id)
	if inst then
		impact(at)
	end
	if info.pellets then
		pellets = model and 1 or 0
		for _ = 2, info.pellets do
			local p, i = one(info.spread)
			tracer(mz, p, id)
			local m = modelAt(i)
			if m and (m == model or not model) then
				if not model then
					model, inst, at = m, i, p
				end
				pellets += 1
			end
		end
	end
	bang(id, mz, true)
	Net.send("Shoot", id, origin, at, model and inst or nil, math.max(1, pellets))
	kick = math.min(kick + (info.pellets and 0.05 or 0.012), 0.08)
	Stance.kick(char, info.pellets and 0.3 or info.damage > 30 and 0.34 or info.auto and 0.07 or 0.16)
	if inst and inst:HasTag("PracticeTarget") then
		Audio.play("plate", 1, 0.96 + math.random() * 0.08)
		E.mark("hit")
	end
end

-- ---------------------------------------------- shields and kit items

local function useItem()
	if not tool or not info or Ui.isOpen() or os.clock() < nextShot then
		return
	end
	if info.kind == "shield" then
		nextShot = os.clock() + 1.25
		Net.send("Bash")
		Audio.play("swish", 1.2, 0.8)
		-- a short step forward
		local root = me.Character and me.Character.PrimaryPart
		if root and not State.inside() then
			root.AssemblyLinearVelocity += root.CFrame.LookVector * V3(1, 0, 1) * 22
		end
	elseif info.kind == "drop" then
		local left = (tool:GetAttribute("ReadyAt") or 0) - workspace:GetServerTimeNow()
		if left > 0 then
			Hud.toast("Ready in " .. math.ceil(left) .. "s.")
			nextShot = os.clock() + 1
			return
		end
		if State.inside() and not info.car then
			Hud.toast("Get out first.")
			nextShot = os.clock() + 1
			return
		end
		nextShot = os.clock() + 0.6
		Net.send("Use", tool:GetAttribute("Gear"))
		Audio.play("thud", 0.7, 1.4)
	end
end

-- --------------------------------------------------------- fire hose

local water: ParticleEmitter? = nil
local function hoseStep()
	local on = held and tool ~= nil and info ~= nil and info.kind == "hose"
	if water then
		water.Enabled = on
	end
	if not on then
		return
	end
	local pos = muzzle()
	local look = workspace.CurrentCamera.CFrame.LookVector
	local best, bd = nil, 54
	for _, m in CollectionService:GetTagged("Blaze") do
		if m.PrimaryPart and (m:GetAttribute("Blaze") or 0) > 0 then
			local to = m.PrimaryPart.Position - pos
			if to.Magnitude < bd and look:Dot(to.Unit) > 0.4 then
				best, bd = m, to.Magnitude
			end
		end
	end
	-- a car that burns out on the road counts as well
	for _, m in CollectionService:GetTagged("Car") do
		local r = m:GetAttribute("Burn") and m.PrimaryPart
		local to = r and r.Position - pos
		if to and to.Magnitude < math.min(bd, 44) and look:Dot(to.Unit) > 0.4 then
			best, bd = m, to.Magnitude
		end
	end
	local char = me.Character
	if best and char and char.PrimaryPart then
		local to = best.PrimaryPart.Position - char.PrimaryPart.Position
		char.PrimaryPart.CFrame = CFrame.lookAt(char.PrimaryPart.Position, char.PrimaryPart.Position + V3(to.X, 0, to.Z))
		if os.clock() > nextShot then
			nextShot = os.clock() + 0.15
			if best:GetAttribute("Burn") then
				Net.quick("Douse")
			else
				Net.quick("Hose", best:GetAttribute("CallId"))
			end
		end
	end
end

-- -------------------------------------------------------------- hands

-- only in a car the mouse turns the camera. On foot it moves the crosshair
function Guns.seat()
	Drive.aim = State.inside() ~= nil and info ~= nil and info.kind == "gun" and info.car == true and not Ui.isTouch()
	ignore()
end

--[[
	On foot with a gun out: the character turns to the crosshair, the camera looks over the right shoulder, and the right mouse
	button gets closer. Phone and controller players look where they walk, and turn to the crosshair when they shoot.
]]
local function stand(dt: number)
	local camera = workspace.CurrentCamera
	local char = me.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char.PrimaryPart
	local gun = tool ~= nil and info ~= nil and info.kind == "gun"
	local foot = hum ~= nil and root ~= nil and hum.Health > 0 and not State.inside() and hum.SeatPart == nil
	local first = foot and firstPerson()
	local blocked: Vector2? = nil
	if gun and foot and hum and root and char then
		local simple = easy()
		local active = not Ui.isOpen() and (not simple or first or steady or held or os.clock() - lastShot < 1.3)
		local from = Stance.chest(char)
		if active and from then
			local goal = aimed()
			Stance.point(char, goal - from, first)
			-- something stands between the gun and the place under the crosshair
			local head = char:FindFirstChild("Head")
			local to = head and goal - head.Position
			local hit = to and not first and to.Magnitude > 3 and workspace:Raycast(head.Position, to * 0.985, params)
			if hit and (hit.Position - goal).Magnitude > 3 then
				local p, seen = camera:WorldToViewportPoint(hit.Position)
				blocked = seen and Vector2.new(p.X, p.Y) or nil
			end
		else
			Stance.point(char, nil, first)
		end
	end
	E.block.Visible = blocked ~= nil and E.cross.Visible
	if blocked then
		E.block.Position = E.place(blocked)
	end

	local over = gun and foot and not first
	shoulder += ((over and 1 or 0) - shoulder) * (1 - math.exp(-dt * 9))
	if hum and root then
		if shoulder > 0.01 and not first and foot then
			hum.CameraOffset = root.CFrame:VectorToObjectSpace(camera.CFrame.RightVector * 1.6 + V3(0, 0.35, 0)) * shoulder
		elseif hum.CameraOffset ~= Vector3.zero then
			hum.CameraOffset = Vector3.zero
		end
	end
	local near = gun and foot and not Ui.isOpen() and (steady or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
	local was = close
	close += ((near and 1 or 0) - close) * (1 - math.exp(-dt * 14))
	if close < 0.005 then
		close = 0
	end
	if foot and (close > 0 or was > 0) then
		camera.FieldOfView = 70 + ((info and info.zoom or 60) - 70) * close
		UserInputService.MouseDeltaSensitivity = camera.FieldOfView / 70
	elseif was > 0 or close > 0 then
		close = 0
		UserInputService.MouseDeltaSensitivity = 1
	end
end

local told = {} -- hints that were already shown
local function equip(t: Tool)
	local id = t:GetAttribute("Gear")
	if not id then
		return
	end
	tool, info = t, Gear.list[id]
	held, reloading = false, false
	E.hud.Visible = info.kind == "gun"
	E.fire.Visible = Ui.isTouch() and info.kind ~= "medkit" and info.kind ~= "tools"
	E.fire.Text = info.kind == "shield" and "PUSH" or info.kind == "drop" and "USE" or info.kind == "hose" and "SPRAY" or "FIRE"
	E.name.Text = info.name
	Guns.seat()
	if info.kind == "hose" then
		local m = t:FindFirstChild("Muzzle", true)
		if m then
			water = new("ParticleEmitter", { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(190, 226, 255)), Rate = 120, Lifetime = NumberRange.new(0.7, 0.9), Speed = NumberRange.new(58, 66), SpreadAngle = Vector2.new(3, 3), Acceleration = V3(0, -26, 0), Size = NumberSequence.new(0.5, 2.6), Transparency = NumberSequence.new(0.25, 0.9), EmissionDirection = Enum.NormalId.Front, Enabled = false, Parent = m })
		end
		Hud.toast("Hold to spray. The fire engine nearby makes it much stronger.")
	elseif info.kind == "medkit" then
		Hud.toast("Walk up to the patient and hold Treat.")
	elseif info.kind == "tools" then
		Hud.toast("Walk up to what is broken and hold Fix it.")
	elseif not told[id] then
		told[id] = true
		if info.kind == "shield" then
			Hud.toast("Bullets stop at the front. Click to push.")
		elseif info.kind == "drop" then
			Hud.toast(info.text .. ".")
		end
	end
end

local function unequip(t: Instance)
	if t == tool then
		tool, info, held = nil, nil, false
		Drive.aim = false
		E.hud.Visible, E.fire.Visible, E.cross.Visible, E.block.Visible = false, false, false, false
		if water then
			water:Destroy()
			water = nil
		end
		if not State.inside() then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		UserInputService.MouseIconEnabled = true
	end
end

local function watch(char: Model)
	char.ChildAdded:Connect(function(c)
		if c:IsA("Tool") then
			equip(c)
		end
	end)
	char.ChildRemoved:Connect(unequip)
	for _, c in char:GetChildren() do
		if c:IsA("Tool") then
			equip(c)
		end
	end
end

local function build()
	local gui = Ui.screen("Guns", 8)
	E.hud = Ui.card(gui, { Size = UDim2.fromOffset(200, 66), Position = UDim2.new(1, -20, 1, -160), AnchorPoint = Vector2.new(1, 1), Visible = false, Accent = C.amber })
	E.name = Ui.label("", 14, { TextColor3 = C.dim, FontFace = Ui.bodyBold, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 20), Parent = E.hud })
	E.ammo = Ui.label("", 25, { FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(14, 26), Size = UDim2.new(1, -28, 0, 32), Parent = E.hud })
	E.cross = new("Frame", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Visible = false, Parent = gui })
	for _, q in { { 0.5, 0, 3, 10 }, { 0.5, 1, 3, 10 }, { 0, 0.5, 10, 3 }, { 1, 0.5, 10, 3 } } do
		new("Frame", { BackgroundColor3 = C.text, Size = UDim2.fromOffset(q[3], q[4]), Position = UDim2.fromScale(q[1], q[2]), AnchorPoint = Vector2.new(q[1], q[2]), Parent = E.cross }, { Ui.corner(1), Ui.stroke(C.ink, 1, 0.4) })
	end
	E.block = new("Frame", { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui })
	for _, turn in { 45, -45 } do
		new("Frame", { BackgroundColor3 = C.red, Size = UDim2.fromOffset(14, 3), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = turn, Parent = E.block }, { Ui.corner(1), Ui.stroke(C.ink, 1, 0.4) })
	end
	-- pixels of the screen to a place in this layer, which leaves out the notch of a phone
	function E.place(p: Vector2): UDim2
		local o = (p - gui.AbsolutePosition - GuiService:GetGuiInset()) / Ui.scale
		return UDim2.fromOffset(o.X, o.Y)
	end
	E.hit = Ui.label("X", 26, { FontFace = Ui.title, TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(200, 34), Parent = E.cross })
	function E.mark(kind: string)
		local d = ({ hit = { "X", C.red }, car = { "X", C.text }, wreck = { "STOPPED", C.good }, stun = { "ZAP", C.blue }, oof = { "OOF", C.good }, shield = { "BLOCKED", C.amber }, peace = { "PEACEFUL", C.good } })[kind]
		if d then
			E.hit.Text, E.hit.TextColor3, E.hit.TextTransparency = d[1], d[2], 0
			Ui.tween(E.hit, { TextTransparency = 1 }, TweenInfo.new(0.35))
			if kind ~= "peace" then
				Audio.play("click", 1.2, 1.5)
			end
		end
	end
	E.fire = new("TextButton", { Text = "FIRE", TextSize = 20, FontFace = Ui.title, TextColor3 = C.text, BackgroundColor3 = rgb(196, 44, 48), BackgroundTransparency = 0.25, AutoButtonColor = false, Size = UDim2.fromOffset(96, 96), Position = UDim2.new(1, -300, 1, -230), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui }, { Ui.corner(30), Ui.stroke(rgb(255, 255, 255), 2.5, 0.35) })
	E.fire.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch then
			held = true
			if info and info.kind == "gun" and not info.auto then
				fire()
			elseif info then
				useItem()
			end
			local conn
			conn = i:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
					held = false
					conn:Disconnect()
				end
			end)
		end
	end)
end

function Guns.start()
	build()
	if me.Character then
		watch(me.Character)
	end
	me.CharacterAdded:Connect(watch)
	State.on("driving", Guns.seat)
	State.on("riding", Guns.seat)
	UserInputService.InputBegan:Connect(function(i, used)
		if not tool or used then
			return
		end
		if i.KeyCode == Enum.KeyCode.ButtonL2 and not State.inside() then
			steady = true
		elseif i.UserInputType == Enum.UserInputType.MouseButton1 or i.KeyCode == Enum.KeyCode.ButtonR1 or i.KeyCode == Enum.KeyCode.ButtonR2 and not State.inside() then
			held = true
			if info.kind == "gun" and not info.auto then
				fire()
			else
				useItem()
			end
		elseif i.KeyCode == Enum.KeyCode.R and info.kind == "gun" then
			task.spawn(reload)
		end
	end)
	UserInputService.InputEnded:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.ButtonL2 then
			steady = false
		elseif i.UserInputType == Enum.UserInputType.MouseButton1 or i.KeyCode == Enum.KeyCode.ButtonR1 or i.KeyCode == Enum.KeyCode.ButtonR2 then
			held = false
		end
	end)
	RunService.PreRender:Connect(function(dt)
		if tool and info then
			if held and info.auto then
				fire()
			end
			if not reloading then
				E.ammo.Text = (tool:GetAttribute("Ammo") or 0) .. " / " .. (info.clip or 0)
			end
			E.cross.Visible = info.kind == "gun" and not Ui.isOpen()
			E.cross.Position = E.place(spot())
			UserInputService.MouseIconEnabled = info.kind ~= "gun" or Ui.isOpen()
		end
		stand(dt)
		hoseStep()
		-- the view jumps up with a shot and comes back. Roblox's own camera goes on from where it was left, so there only the
		-- difference to the last frame counts. Ours starts from scratch every time
		local cam = workspace.CurrentCamera
		local now = kick > 0.0005 and kick * 0.5 or 0
		if cam.CameraType == Enum.CameraType.Scriptable then
			jumped = 0
		end
		if now ~= jumped then
			cam.CFrame *= CFrame.Angles(now - jumped, 0, 0)
		end
		jumped = now
		kick *= math.exp(-dt * 14)
	end)
	Net.on("HitMark", function(kind)
		E.mark(kind)
	end)
	-- officer: the one who shot, when it was no player
	Net.on("Shot", function(who, id, from, to, officer)
		if who ~= me.UserId then
			local p = Players:GetPlayerByUserId(who)
			local char = officer or p and p.Character
			local tip = nil
			if char then
				if not officer then
					Stance.point(char, to - from)
				end
				Stance.kick(char, 0.16)
				tip = char:FindFirstChild("Muzzle", true)
			end
			tracer(tip and tip.WorldPosition or from, to, id)
			bang(id, from, false)
		end
	end)
	me:GetAttributeChangedSignal("Stunned"):Connect(function()
		local left = (me:GetAttribute("Stunned") or 0) - workspace:GetServerTimeNow()
		local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if left > 0 and hum then
			hum:UnequipTools()
			hum.PlatformStand = true
			Hud.toast("Zapped!", "warn")
			task.delay(left, function()
				hum.PlatformStand = false
			end)
		end
	end)
end

return Guns
