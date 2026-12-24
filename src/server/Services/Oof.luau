--[[
	Oof: going down without being shot. The hardest crashes throw the driver through the windshield, and an exploding car
	takes whoever sits in it. The body goes limp, a few seconds later the player is back right where it happened, behind
	the wheel. It costs time, never money.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Impact = require(Shared.Impact)
local Net = require(Shared.Net)
local Ragdoll = require(script.Parent.Ragdoll)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Oof = {}
local thrown: { [Model]: Vector3 } = {} -- [character] = the speed it flies off with

local lines = {
	[Impact.POLE] = { "The tree won.", "It was there first.", "Trees don't move over." },
	[Impact.WALL] = { "The wall didn't move.", "Seat belts exist.", "Straight through the windshield." },
}

-- why: the line under the big word. push: the speed the body flies off with
function Oof.down(player: Player, why: string, push: Vector3?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return
	end
	thrown[char] = push or V3(0, 10, 0)
	Vehicles.eject(player)
	Net.send(player, "Oof", why)
	hum.Health = 0
end

local function onCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	Ragdoll.ready(hum)
	hum.Died:Once(function()
		Ragdoll.on(char, thrown[char])
		thrown[char] = nil
	end)
end

function Oof.start()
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
	-- a hit so hard that nobody stays in the seat
	Vehicles.hardHit = function(player: Player, hard: number, kind: number, vel: Vector3)
		if hard < Config.OofSpeed or not lines[kind] or player:GetAttribute("Opening") then
			return
		end
		local list = lines[kind]
		Oof.down(player, list[math.random(#list)], V3(vel.X, 0, vel.Z) * 0.35 + V3(0, 34, 0))
	end
end

return Oof
