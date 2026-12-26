--[[
	Patrol: the officers on foot, as this device shows them. The server moves them, here they hold their guns with both hands,
	point them at whoever they are after, and say what they have to say.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Stance = require(script.Parent.Stance)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local Patrol = {}
local all: { [Model]: boolean } = {}

local function follow(model: Instance)
	if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
		return
	end
	all[model] = true
	local function gun(c: Instance)
		if c.Name ~= "Gun" then
			return
		end
		local id = c:GetAttribute("Gear")
		for _ = 1, 40 do
			local handle = c:FindFirstChild("Handle")
			if c.Parent ~= model or handle and Stance.take(model, handle :: BasePart, id) then
				return
			end
			task.wait(0.05)
		end
	end
	model.ChildAdded:Connect(gun)
	local now = model:FindFirstChild("Gun")
	if now then
		task.spawn(gun, now)
	end
end

-- words over somebody's head, for as long as it takes to read them
local function say(model: Model?, text: string)
	local head = model and model:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("Words")
	if old then
		old:Destroy()
	end
	local b = new("BillboardGui", { Name = "Words", Size = UDim2.fromOffset(300, 60), StudsOffsetWorldSpace = Vector3.new(0, 2.1, 0), MaxDistance = 170, LightInfluence = 0, Parent = head })
	local card = new("Frame", { BackgroundColor3 = C.plate, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.86), Parent = b }, { Ui.corner(12), Ui.pad(12, 0), Ui.stroke(C.ink, 2, 0.1) })
	Ui.label(text, 17, { FontFace = Ui.head, TextColor3 = C.ink, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0), Parent = card })
	local s = new("UIScale", { Scale = 0.4, Parent = card })
	TweenService:Create(s, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2.4, function()
		b:Destroy()
	end)
end

function Patrol.start()
	CollectionService:GetInstanceAddedSignal("Officer"):Connect(follow)
	CollectionService:GetInstanceRemovedSignal("Officer"):Connect(function(m)
		all[m] = nil
	end)
	for _, m in CollectionService:GetTagged("Officer") do
		follow(m)
	end
	Net.on("Say", say)
	RunService.PreSimulation:Connect(function()
		for model in all do
			local id = model:GetAttribute("Aim")
			local p = id and Players:GetPlayerByUserId(id)
			local to = p and p.Character and Stance.chest(p.Character)
			local from = to and Stance.chest(model)
			Stance.point(model, to and from and to - from or nil)
		end
	end)
end

return Patrol
