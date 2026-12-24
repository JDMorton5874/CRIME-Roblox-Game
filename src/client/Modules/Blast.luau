--[[
	Blast: fire and explosions, as they look and sound. Which car burns and when it blows up is the server's decision
	(Burn), this only shows it: flames under the hood that grow until the end, the fireball, wheels and metal that fly off,
	and the black wreck that is left over. A bang and a mess, nothing else.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Crunch = require(script.Parent.Crunch)
local Drive = require(script.Parent.Drive)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Blast = {}
local rng = Random.new()
local FAR = 900 -- studs from which an explosion is worth showing
local pace = 1 / 60 -- how long a frame takes here, on average

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function emitter(parent: Instance, o: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end
local function grow(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function fade(from: number, hold: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(hold, from), NumberSequenceKeypoint.new(1, 1) })
end

-- ------------------------------------------------------------- burning

local burning: { [Model]: any } = {}

local function light(model: Model)
	local root = model.PrimaryPart
	if burning[model] or not root then
		return
	end
	local hood = root:FindFirstChild("Hood")
	local at = Instance.new("Attachment")
	at.Position = hood and hood:IsA("Attachment") and hood.Position or V3(0, 1.4, -root.Size.Z / 2 + 2)
	at.Parent = root
	local flames = emitter(at, {
		Texture = FIRE, Rate = 30, Lifetime = NumberRange.new(0.35, 0.8), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(24, 24), Acceleration = V3(0, 9, 0), Drag = 1,
		Size = grow(1.5, 0.3), Transparency = fade(0.1, 0.5), Color = ColorSequence.new(rgb(255, 214, 120), rgb(255, 88, 20)), LightEmission = 0.75, LightInfluence = 0, ZOffset = 1.6, RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360),
	})
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = rgb(255, 146, 60), 16, 2
	lamp.Parent = at
	local sound = Audio.loop(Audio.fire, at, 220)
	burning[model] = { at = at, flames = flames, lamp = lamp, sound = sound, since = os.clock() }
end
local function out(model: Model)
	local b = burning[model]
	if b then
		burning[model] = nil
		b.at:Destroy()
	end
end

local function step()
	local now, clock = workspace:GetServerTimeNow(), os.clock()
	for model, b in burning do
		local when = model:GetAttribute("Burn")
		local burnt = model:GetAttribute("Burnt")
		if not model.Parent or not (when or burnt) then
			out(model)
		else
			-- it grows towards the end. A wreck burns down again
			local k = burnt and math.clamp(1.3 - (clock - (b.burnt or clock)) / 9, 0, 1.3) or math.clamp((clock - b.since) / 8, 0.25, 1) + (when - now < 4 and 0.35 or 0)
			if burnt and not b.burnt then
				b.burnt = clock
				b.at.Position = V3(0, 0.6, 0)
			end
			b.flames.Rate = 24 + 30 * k
			b.flames.Size = grow(1.8 + 2.8 * k, 0.4)
			b.lamp.Brightness = (2 + math.noise(clock * 9, 3) * 1.6) * k
			b.lamp.Range = 12 + 14 * k
			b.sound.Volume = 0.5 * math.min(k, 1)
		end
	end
end

-- ----------------------------------------------------------- exploding

-- how many of n particles this device should show: all of them when it runs smoothly, a third when it struggles
local function some(n: number): number
	return math.ceil(n * math.clamp(1.6 - pace * 38, 0.34, 1))
end

local function chunk(at: Vector3, src: BasePart?, size: Vector3, color: Color3)
	local p: BasePart
	if src then
		p = src:Clone()
		p:ClearAllChildren()
		p.Anchored = false
	else
		p = Instance.new("Part")
		p.Size, p.Material = size, Enum.Material.CorrodedMetal
	end
	p.Color = color
	p.CollisionGroup = "Npc"
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless, p.CastShadow = true, false, false, false, false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.6, 0.35)
	p.CFrame = CFrame.new(at + V3(rng:NextNumber(-3, 3), rng:NextNumber(1, 3), rng:NextNumber(-3, 3))) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
	local a = rng:NextNumber(0, math.pi * 2)
	p.AssemblyLinearVelocity = V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(18, 58) + V3(0, rng:NextNumber(40, 92), 0)
	p.AssemblyAngularVelocity = V3(rng:NextNumber(-16, 16), rng:NextNumber(-16, 16), rng:NextNumber(-16, 16))
	p.Parent = workspace
	Debris:AddItem(p, rng:NextNumber(6, 9))
end

-- the burnt out shell: black, no glass, no lamps
local function char(model: Model)
	for _, p in model:GetDescendants() do
		-- wheels and all, but nobody who still sits in it
		if p:IsA("BasePart") and p.Transparency < 1 and not p:IsA("Seat") and p.Parent and not p.Parent:FindFirstChildOfClass("Humanoid") then
			if p.Name:find("Glass") or p.Name:find("Light") or p.Name:find("Lens") or p.Name:find("Blink") then
				p.LocalTransparencyModifier = 1
			else
				p.Color = rgb(30, 28, 27)
				p.Material = Enum.Material.CorrodedMetal
				p.Reflectance = 0
			end
		end
	end
end

-- hop, turn: only for the device that works the wreck out
function Blast.boom(at: Vector3, model: Model?, hop: Vector3?, turn: Vector3?)
	local eye = workspace.CurrentCamera.CFrame.Position
	local d = (at - eye).Magnitude
	if d > FAR then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = at + V3(0, 1, 0)
	a.Parent = workspace.Terrain
	Debris:AddItem(a, 8)
	-- a white flash, then a ball of fire that rolls upwards and turns into smoke
	emitter(a, { Texture = SPARK, Enabled = false, Lifetime = NumberRange.new(0.1, 0.16), Speed = NumberRange.new(0), Size = grow(30, 8), Transparency = fade(0.1, 0.3), Color = ColorSequence.new(rgb(255, 244, 214)), LightEmission = 1, LightInfluence = 0 }):Emit(2)
	emitter(a, {
		Texture = FIRE, Enabled = false, Lifetime = NumberRange.new(0.45, 1.05), Speed = NumberRange.new(10, 40), SpreadAngle = Vector2.new(180, 180), Drag = 4, Acceleration = V3(0, 26, 0),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(0.35, 13), NumberSequenceKeypoint.new(1, 6) }), Transparency = fade(0.05, 0.55),
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 236, 170)), ColorSequenceKeypoint.new(0.4, rgb(255, 134, 36)), ColorSequenceKeypoint.new(1, rgb(96, 30, 12)) }),
		LightEmission = 0.9, LightInfluence = 0, RotSpeed = NumberRange.new(-120, 120), Rotation = NumberRange.new(0, 360),
	}):Emit(some(20))
	emitter(a, {
		Texture = SMOKE, Enabled = false, Lifetime = NumberRange.new(2.2, 4.6), Speed = NumberRange.new(6, 24), SpreadAngle = Vector2.new(80, 80), Drag = 1.6, Acceleration = V3(0, 9, 0),
		-- it rolls in once the fire is through
		Size = grow(6, 26), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.95), NumberSequenceKeypoint.new(0.26, 0.5), NumberSequenceKeypoint.new(0.6, 0.66), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(rgb(74, 70, 68), rgb(120, 118, 118)), LightInfluence = 0.9, ZOffset = -1, RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360),
	}):Emit(some(11))
	emitter(a, {
		Texture = SPARK, Enabled = false, Lifetime = NumberRange.new(0.6, 1.5), Speed = NumberRange.new(46, 120), SpreadAngle = Vector2.new(85, 85), Acceleration = V3(0, -110, 0), Drag = 0.6,
		Size = grow(0.55, 0.06), Color = ColorSequence.new(rgb(255, 220, 130), rgb(255, 96, 20)), LightEmission = 1, LightInfluence = 0, Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.8),
	}):Emit(some(32))
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = rgb(255, 176, 96), 60, 14
	lamp.Parent = a
	TweenService:Create(lamp, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

	-- sound needs time to get here
	task.delay(d / 1200, function()
		Crunch.blast(at)
	end)
	Drive.shake = math.max(Drive.shake, math.clamp(1.9 - d / 110, 0, 1.6))
	if d < 420 then
		for _ = 1, some(6) do
			chunk(at, nil, V3(rng:NextNumber(0.6, 2.2), 0.12, rng:NextNumber(0.5, 1.4)), rgb(40, 38, 37))
		end
		local visual = model and model:FindFirstChild("Visual")
		local wheel = model and (model:FindFirstChild("WheelFL", true) or model:FindFirstChild("WheelRL", true))
		if visual and wheel and wheel:IsA("BasePart") then
			chunk(at, wheel, wheel.Size, rgb(34, 33, 33))
			chunk(at, wheel, wheel.Size, rgb(34, 33, 33))
		end
	end
	if model then
		char(model)
		local root = model.PrimaryPart
		if hop and root then
			-- once the driver's seat is empty the car is nobody's for a moment
			task.wait()
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = hop, turn or Vector3.zero
		end
	end
end

-- --------------------------------------------------------------- start

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local function look()
		if model:GetAttribute("Burn") or model:GetAttribute("Burnt") then
			light(model)
		end
		if model:GetAttribute("Burnt") then
			char(model)
		end
	end
	model:GetAttributeChangedSignal("Burn"):Connect(look)
	model:GetAttributeChangedSignal("Burnt"):Connect(look)
	look()
end

function Blast.start()
	for _, m in CollectionService:GetTagged("Car") do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal("Car"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("Car"):Connect(function(m)
		out(m :: Model)
	end)
	Net.on("Boom", Blast.boom)
	RunService.PreRender:Connect(function(dt)
		pace += (dt - pace) * 0.05
		step()
	end)
end

return Blast
