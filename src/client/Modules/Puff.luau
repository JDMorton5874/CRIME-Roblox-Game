--[[
	Puff: how an officer leaves. This is a game for teens: he falls over, says OOF, and is gone in a cloud with a few stars.
	His cap stays on the ground for a moment. Nobody bleeds and nobody dies.
]]
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Audio)
local Ui = require(script.Parent.Ui)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local new, C = Ui.new, Ui.color
local Puff = {}

-- the word, right where it happens
function Puff.word(at: Vector3)
	local a = Instance.new("Attachment")
	a.WorldPosition = at + V3(0, 3.4, 0)
	a.Parent = workspace.Terrain
	local b = new("BillboardGui", { Size = UDim2.fromScale(7, 3), LightInfluence = 0, MaxDistance = 260, Parent = a })
	local l = Ui.label("OOF!", 60, { FontFace = Ui.title, TextColor3 = C.gold, Edge = true, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Rotation = math.random(-12, 12), Parent = b })
	local s = new("UIScale", { Scale = 0.2, Parent = l })
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(b, TweenInfo.new(1.1), { StudsOffsetWorldSpace = V3(0, 1.6, 0) }):Play()
	Debris:AddItem(a, 1.15)
end

local function burst(a: Attachment, n: number, o: { [string]: any })
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Parent = a
	e:Emit(n)
end

function Puff.at(at: Vector3)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	burst(a, 16, {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(255, 255, 255), rgb(206, 220, 240)), Lifetime = NumberRange.new(0.5, 0.95), Speed = NumberRange.new(5, 12), SpreadAngle = Vector2.new(180, 180), Drag = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.3, 3.4), NumberSequenceKeypoint.new(1, 4.2) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.45, 0.25), NumberSequenceKeypoint.new(1, 1) }), LightInfluence = 0.2, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
	})
	burst(a, 9, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(C.gold), Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -34, 0), Size = NumberSequence.new(1.1, 0), LightEmission = 1, LightInfluence = 0, RotSpeed = NumberRange.new(-200, 200),
	})
	Audio.at("swish", at, 1.4, 0.75, 180)
	Debris:AddItem(a, 1.4)
end

-- what he wore on his head falls down and lies there
function Puff.hat(p: BasePart, vel: Vector3)
	for _, d in p:GetChildren() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
	p.Parent = workspace.CurrentCamera
	p.Anchored, p.CanCollide, p.Massless = false, true, false
	p.CollisionGroup = "Loose"
	p.LocalTransparencyModifier = 0
	p.AssemblyLinearVelocity = vel + V3(math.random(-5, 5), 13, math.random(-5, 5))
	p.AssemblyAngularVelocity = V3(math.random(-6, 6), math.random(-9, 9), math.random(-6, 6))
	task.delay(4, function()
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
	end)
	Debris:AddItem(p, 4.7)
end

return Puff
