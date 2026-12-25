--[[
	Wreck: the parts a car loses. A torn bumper, a hood that folded, a dented door, a wheel, bits of sheet metal and glass.
	They are modelled in Blender and painted like the car they came from. Every car loses each of them only once, until it
	is repaired.
]]
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Wreck = {}
local rng = Random.new()
local MOST = 48 -- pieces at the same time
local WHITE = Color3.new(1, 1, 1)
local assets = ReplicatedStorage:WaitForChild("Assets")
local folder = Instance.new("Folder")
folder.Name = "Scrap"
folder.Parent = workspace

-- what has the paint of the car on it. The rest is rubber, chrome and rust
local painted = { Bumper = true, Hood = true, Door = true, Fender = true, Mirror = true, ShardA = true, ShardB = true, ShardC = true }
local shards = { "ShardA", "ShardB", "ShardC" }

local function spin(k: number): Vector3
	return V3(rng:NextNumber(-k, k), rng:NextNumber(-k, k), rng:NextNumber(-k, k))
end
local function release(p: BasePart, vel: Vector3, turn: number, secs: number)
	p.CollisionGroup = "Loose"
	p.CanTouch, p.CanQuery = false, false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.55, 0.28)
	p.AssemblyLinearVelocity = vel
	p.AssemblyAngularVelocity = spin(turn)
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, secs), { Transparency = 1 }):Play()
	Debris:AddItem(p, secs + 0.8)
end

-- One part, by name. cf: where it was on the car. char: burnt black
function Wreck.throw(name: string, cf: CFrame, vel: Vector3, paint: Color3, secs: number, scale: number?, char: boolean?)
	local kit = assets:FindFirstChild("Wreck")
	local src = kit and kit:FindFirstChild(name)
	if not src or #folder:GetChildren() > MOST then
		return
	end
	local p = src:Clone() :: MeshPart
	p.Size *= scale or 1
	p.CFrame = cf
	p.Color = char and rgb(46, 43, 41) or painted[name] and paint or WHITE
	if char then
		p.Material = Enum.Material.CorrodedMetal
	end
	release(p, vel, p.Size.Magnitude > 4 and 7 or 18, secs)
end

-- a bit of torn sheet metal in the color of the car
function Wreck.shard(at: Vector3, vel: Vector3, paint: Color3, scale: number?, char: boolean?)
	Wreck.throw(shards[rng:NextInteger(1, 3)], CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), vel, paint, rng:NextNumber(4, 7), scale or rng:NextNumber(0.35, 0.8), char)
end

function Wreck.glass(at: Vector3, vel: Vector3)
	if #folder:GetChildren() > MOST then
		return
	end
	local p = Instance.new("Part")
	p.Size = V3(rng:NextNumber(0.12, 0.4), 0.05, rng:NextNumber(0.12, 0.4))
	p.Color, p.Material, p.Transparency, p.CastShadow = rgb(196, 222, 232), Enum.Material.Glass, 0.35, false
	p.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
	release(p, vel, 20, rng:NextNumber(3, 5))
end

-- ------------------------------------------------------- what comes off

-- by the side that was hit: { part, how hard it has to be, where it sat }
local OFF = {
	front = { { "Bumper", 62, V3(0, -0.6, -1) }, { "Grille", 76, V3(0, -0.2, -1) }, { "Fender", 96, V3(0.9, 0, -0.6) }, { "Hood", 122, V3(0, 0.7, -0.6) }, { "Wheel", 168, V3(0.9, -0.5, -0.6) } },
	back = { { "Bumper", 70, V3(0, -0.6, 1) }, { "Muffler", 86, V3(0.3, -0.8, 0.9) }, { "Fender", 112, V3(-0.9, 0, 0.6) } },
	side = { { "Mirror", 42, V3(1, 0.7, -0.25) }, { "Fender", 84, V3(1, 0, -0.6) }, { "Door", 114, V3(1, 0.2, 0) }, { "Wheel", 164, V3(1, -0.5, 0.6) } },
}
local lost: { [Model]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- at: where it was hit. away: out of the car. vel: how fast it was. hard: how much of that is gone
function Wreck.hit(model: Model, at: Vector3, away: Vector3, vel: Vector3, hard: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local body = model:FindFirstChild("Visual") and (model :: any).Visual:FindFirstChild("Body")
	local paint = body and body.Color or rgb(90, 90, 96)
	local function throw(k: number): Vector3
		return vel * rng:NextNumber(0.3, 0.75) + away * rng:NextNumber(6, 24) + V3(rng:NextNumber(-12, 12), rng:NextNumber(8, 26), rng:NextNumber(-12, 12)) * k
	end
	for _ = 1, math.floor(math.clamp((hard - 38) / 20, 0, 4)) do
		Wreck.shard(at, throw(1), rng:NextNumber() < 0.6 and paint or rgb(40, 41, 45))
	end
	for _ = 1, math.floor(math.clamp((hard - 55) / 9, 0, 9)) do
		Wreck.glass(at + V3(0, 1, 0), throw(1))
	end
	if not model:GetAttribute("Dents") then
		lost[model] = nil -- fresh from the shop
	end
	local gone = lost[model] or {}
	lost[model] = gone
	local p, half = root.CFrame:PointToObjectSpace(at), root.Size / 2
	local long = math.abs(p.Z) / half.Z > math.abs(p.X) / half.X
	local side = p.X < 0 and -1 or 1
	for _, q in OFF[long and (p.Z < 0 and "front" or "back") or "side"] do
		if hard > q[2] * rng:NextNumber(0.94, 1.1) and not gone[q[1]] then
			gone[q[1]] = true
			local spot = V3(q[3].X * (long and rng:NextNumber() < 0.5 and -1 or 1) * (long and 1 or side), q[3].Y, q[3].Z) * half * 1.06
			local cf = root.CFrame * CFrame.new(spot) * CFrame.Angles(0, long and p.Z > 0 and math.pi or not long and -side * math.pi / 2 or 0, 0)
			Wreck.throw(q[1], cf, throw(0.7), paint, rng:NextNumber(8, 13))
		end
	end
end

-- a car that blew up: everything at once, and black
function Wreck.burst(at: Vector3, share: number)
	for _, name in { "Hood", "Door", "Wheel", "Bumper", "Wheel", "Muffler", "Fender", "Door" } do
		if rng:NextNumber() < share then
			local a = rng:NextNumber(0, math.pi * 2)
			Wreck.throw(name, CFrame.new(at + V3(math.cos(a) * 3, rng:NextNumber(1, 3), math.sin(a) * 3)) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), V3(math.cos(a), 0, math.sin(a)) * rng:NextNumber(18, 56) + V3(0, rng:NextNumber(40, 90), 0), WHITE, rng:NextNumber(7, 11), 1, true)
		end
	end
	for _ = 1, math.ceil(5 * share) do
		Wreck.shard(at + V3(0, 1.5, 0), V3(rng:NextNumber(-60, 60), rng:NextNumber(30, 90), rng:NextNumber(-60, 60)), WHITE, rng:NextNumber(0.5, 1.1), true)
	end
end

return Wreck
