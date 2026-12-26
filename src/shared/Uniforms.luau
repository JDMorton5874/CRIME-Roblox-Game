--[[
	Uniforms: dresses an officer. A normal Roblox body, our own uniform on it, and the things from Assets.Police.Wear, which
	are modelled in Blender (tools/blender/officer.py). No two of them look the same. The more stars, the heavier they come:
	cap and shirt, then a vest, then a helmet and plates.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gear = require(script.Parent.Gear)

local rgb = Color3.fromRGB
local Uniforms = {}

local image = {
	short = "rbxassetid://75935201332804", long = "rbxassetid://86011723733111", combat = "rbxassetid://86864765357567",
	pants = "rbxassetid://127910877142691", cargo = "rbxassetid://123839900244861",
}
local skins = { rgb(240, 194, 158), rgb(228, 174, 134), rgb(204, 146, 106), rgb(166, 110, 76), rgb(120, 78, 52), rgb(86, 56, 40) }
local hairs = { rgb(28, 22, 20), rgb(52, 34, 24), rgb(92, 58, 34), rgb(150, 100, 52), rgb(214, 172, 96), rgb(128, 126, 124) }

local function weld(to: BasePart, p: BasePart, c0: CFrame, name: string?)
	local w = Instance.new("Weld")
	w.Name = name or "Hold"
	w.Part0, w.Part1, w.C0 = to, p, c0
	w.Parent = p
	p.CFrame = to.CFrame * c0
end

-- puts one of the shapes on a part of the body
local function wear(rig: Model, name: string, on: string, color: Color3?)
	local part = rig:FindFirstChild(on) :: BasePart
	local p = ReplicatedStorage.Assets.Police.Wear[name]:Clone()
	p.Color = color or p.Color
	p.CollisionGroup = "People"
	p.Parent = rig:FindFirstChild("Wear")
	weld(part, p, CFrame.new(p:GetAttribute("Offset")))
end

function Uniforms.officer(stars: number, rng: Random): Model
	local woman = rng:NextNumber() < 0.5
	local who = woman and "Woman" or "Man"
	local rig = ReplicatedStorage.Assets.Police[who]:Clone()
	rig.Name = "Officer"
	local skin = skins[rng:NextInteger(1, #skins)]
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			p.Color = skin
			p.CollisionGroup = "People"
		end
	end
	local colors = rig:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	for _, k in { "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" } do
		(colors :: any)[k] = skin
	end
	colors.Parent = rig
	local heavy = stars >= 4
	local shirt, pants = Instance.new("Shirt"), Instance.new("Pants")
	shirt.ShirtTemplate = heavy and image.combat or rng:NextNumber() < 0.65 and image.short or image.long
	pants.PantsTemplate = heavy and image.cargo or image.pants
	shirt.Parent, pants.Parent = rig, rig
	local bag = Instance.new("Model")
	bag.Name = "Wear"
	bag.Parent = rig
	wear(rig, (heavy and "Heavy" or stars >= 3 and "Vest" or "Patrol") .. who, "UpperTorso")
	wear(rig, heavy and "Helmet" or "Cap", "Head")
	if not heavy then
		wear(rig, woman and (rng:NextNumber() < 0.5 and "HairBun" or "HairTail") or "HairShort", "Head", hairs[rng:NextInteger(1, #hairs)])
	end
	if not heavy and rng:NextNumber() < 0.4 then
		wear(rig, "Shades", "Head")
	end
	return rig
end

-- a gun in the right hand. The client bends the arms to it (see Stance)
function Uniforms.arm(rig: Model, id: string)
	local old = rig:FindFirstChild("Gun")
	if old then
		old:Destroy()
	end
	local src = ReplicatedStorage.Assets.Gear[id]
	local size = Gear.list[id].size or 1
	local gun = src:Clone()
	gun.Name = "Gun"
	gun:SetAttribute("Gear", id)
	gun:ScaleTo(size)
	local handle, shape = gun.Handle, gun.Shape
	for _, d in gun:GetDescendants() do
		if d:IsA("WeldConstraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.Massless = false, false, false, false, true
			d.CollisionGroup = "People"
		end
	end
	local rel = src.Handle.CFrame:ToObjectSpace(src.Shape.CFrame)
	local hand = rig:FindFirstChild("RightHand") :: BasePart
	local grip = Instance.new("Weld")
	grip.Name = "RightGrip"
	grip.Part0, grip.Part1, grip.C0 = hand, handle, hand.RightGripAttachment.CFrame
	handle.CFrame = hand.CFrame * grip.C0
	weld(handle, shape, CFrame.new(rel.Position * size) * rel.Rotation)
	gun.Parent = rig
	grip.Parent = hand
end

return Uniforms
