--[[
	Oof: going down. Head first into something solid at more than 100 mph throws the driver out through the windshield.
	An exploding car takes whoever sits in it, they stay in their seat. The body goes limp (see the client's Limp), and a
	few seconds later the player is back right where it happened, behind the wheel. It costs time, never money.
]]
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Impact = require(Shared.Impact)
local Net = require(Shared.Net)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Oof = {}
local FAR = 500 -- studs from which others get to see it
local pushed: { [Model]: Vector3 } = {} -- [character] = the speed it falls over with

local lines = {
	[Impact.POLE] = { "The tree won.", "It was there first.", "Trees don't move over." },
	[Impact.WALL] = { "The wall didn't move.", "Seat belts exist.", "Straight through the windshield." },
}

local function show(char: Model, vel: Vector3, car: Model?)
	local at = char:GetPivot().Position
	for _, p in Players:GetPlayers() do
		local pos = Vehicles.position(p)
		if p.Character == char or pos and (pos - at).Magnitude < FAR then
			Net.send(p, "Limp", char, vel, car)
		end
	end
end

-- Fixes the body in the pose it has right now, to a car or to the spot it is on. The head drops
local function hold(char: Model, to: BasePart?)
	char:SetAttribute("Limp", true)
	local parts = {}
	for _, d in char:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("Motor6D") or d:IsA("BallSocketConstraint") then
			d.Enabled = false
		elseif d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	local head = char:FindFirstChild("Head")
	if to and head and head:IsA("BasePart") then
		local neck = head.CFrame * CFrame.new(0, -head.Size.Y / 2, 0)
		local nod = neck * CFrame.Angles(math.rad(-38), 0, math.rad(9)) * neck:Inverse()
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") and (d == head or d.Parent and d.Parent:IsA("Accessory")) then
				d.CFrame = nod * d.CFrame
			end
		end
	end
	for _, p in parts do
		p.CanCollide, p.CanTouch = false, false
		if to then
			p.Massless = true
			local w = Instance.new("Weld")
			w.Name, w.Part0, w.Part1 = "Hold", to, p
			w.C0 = to.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
		else
			p.Anchored = true
		end
	end
end

-- why: the line under the big word. vel: how fast somebody on foot falls over. Whoever sits in a car stays in their seat
function Oof.down(player: Player, why: string, vel: Vector3?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 or char:GetAttribute("Limp") then
		return
	end
	local seat = hum.SeatPart
	local car = seat and seat:FindFirstAncestorOfClass("Model")
	if car and car.PrimaryPart then
		hold(char, car.PrimaryPart)
	else
		pushed[char] = vel or V3(0, 4, 0)
	end
	Net.send(player, "Oof", why)
	hum.Health = 0
end

-- Out through the windshield. Everybody close by sees the flight at once. The seat is only given up when the car has come
-- to rest here as well: what the driver's device says about it is always a moment old
local function out(player: Player, car: Model, why: string, vel: Vector3)
	local char = player.Character
	if not char or char:GetAttribute("Out") then
		return
	end
	char:SetAttribute("Out", true)
	show(char, vel, car)
	task.delay(0.4, Oof.down, player, why)
end

local function onCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
	hum.Died:Once(function()
		if not char:GetAttribute("Limp") and char.PrimaryPart then
			-- on foot, whatever it was
			local was = char.PrimaryPart.AssemblyLinearVelocity
			hold(char)
			show(char, pushed[char] or V3(was.X, 4, was.Z))
		end
		pushed[char] = nil
	end)
end

function Oof.start()
	-- bodies touch the ground, walls and cars, but not each other, people or small loose things
	if not PhysicsService:IsCollisionGroupRegistered("Body") then
		PhysicsService:RegisterCollisionGroup("Body")
	end
	for _, other in { "Body", "People", "Npc", "NoCars" } do
		PhysicsService:CollisionGroupSetCollidable("Body", other, false)
	end
	local function join(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	-- side: how much of the hit came from straight ahead, 1 is all of it
	Vehicles.hardHit = function(player: Player, model: Model, hard: number, kind: number, ahead: number, vel: Vector3)
		if player:GetAttribute("Opening") or not Impact.flies(hard, kind, ahead) then
			return
		end
		local list = lines[kind]
		for _, p in Players:GetPlayers() do
			if Vehicles.of(p) == model then
				out(p, model, list[math.random(#list)], vel)
			end
		end
	end
end

return Oof
