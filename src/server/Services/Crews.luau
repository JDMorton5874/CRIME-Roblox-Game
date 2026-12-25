--[[
	Crews: choosing a team, the gear and vehicles that come with it, and where you wake up.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeamService = game:GetService("Teams")

local Shared = ReplicatedStorage.Shared
local Gear = require(Shared.Gear)
local Net = require(Shared.Net)
local Spots = require(Shared.MapSpots)
local Teams = require(Shared.Teams)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)
local Heat = require(script.Parent.Heat)
local HotList = require(script.Parent.HotList)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Crews = {}
local lastCar = {}
local lastSwitch = {}
local wakeAt = {} -- [player] = "hospital" after a knock-out
local teamObjects = {}

local home = {
	Police = CFrame.new(-880, 0.85, -388),
	Rescue = CFrame.new(-830, 0.85, 88),
	Tow = CFrame.new(-430, 0.6, 896),
}

-- ------------------------------------------------------------- gear

local function makeTool(id: string): Tool
	local info = Gear.list[id]
	local tool = Instance.new("Tool")
	tool.Name = info.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("Gear", id)
	tool:SetAttribute("Ammo", info.clip)
	local model = ReplicatedStorage.Assets.Gear[id]:Clone()
	model:ScaleTo(info.size or 1)
	for _, c in model:GetChildren() do
		c.Parent = tool
	end
	return tool
end

function Crews.has(player: Player, id: string): boolean
	local data = Data.get(player)
	local team = player:GetAttribute("Team")
	if not data or not team then
		return false
	end
	if team == "Street" and data.guns[id] then
		return true
	end
	for _, g in Teams.list[team].gear do
		if g[1] == id then
			return Economy.level(player, team) >= g[2]
		end
	end
	return false
end

local away: { [Player]: { [string]: number } } = {} -- broken or used up, back at this time

-- Takes an item out of the bag for a while
function Crews.hold(player: Player, id: string, seconds: number)
	away[player] = away[player] or {}
	away[player][id] = os.clock() + seconds
	Crews.equip(player)
	task.delay(seconds + 0.1, function()
		if player.Parent then
			Crews.equip(player)
		end
	end)
end

local function ready(player: Player, id: string): boolean
	local t = away[player] and away[player][id]
	return Crews.has(player, id) and not (t and os.clock() < t)
end

-- A vest is simply more health
function Crews.vest(player: Player)
	local team = player:GetAttribute("Team")
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not team or not hum or hum.Health <= 0 then
		return
	end
	local max = 100 + Teams.vest(team, Economy.level(player, team))
	if hum.MaxHealth ~= max then
		local share = hum.Health / hum.MaxHealth
		hum.MaxHealth = max
		hum.Health = max * share
	end
end

function Crews.equip(player: Player)
	local pack = player:FindFirstChildOfClass("Backpack")
	if not pack then
		return
	end
	local have = {}
	for _, holder in { pack, player.Character } do
		if holder then
			for _, t in holder:GetChildren() do
				if t:IsA("Tool") then
					local id = t:GetAttribute("Gear")
					if id and not have[id] and ready(player, id) then
						have[id] = true
					else
						t:Destroy()
					end
				end
			end
		end
	end
	Crews.vest(player)
	for _, id in Gear.order do
		if not have[id] and ready(player, id) then
			makeTool(id).Parent = pack
		end
	end
end

-- ------------------------------------------------------------ teams

function Crews.set(player: Player, team: string, travel: boolean?)
	player:SetAttribute("Team", team)
	player:SetAttribute("Level", Economy.level(player, team))
	player.Neutral = false
	player.Team = teamObjects[team]
	local stats = player:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Level") then
		stats.Level.Value = Economy.level(player, team)
	end
	Crews.equip(player)
	if travel then
		if team == "Street" then
			task.spawn(Heat.wake, player, "garage")
		else
			Heat.move(player, home[team])
		end
	end
end

local function switch(player: Player, team: string)
	if not Teams.list[team] then
		return false, "That did not work."
	end
	if player:GetAttribute("Team") == team then
		return true
	end
	if Heat.get(player) > 0 then
		return false, "Not while you're wanted."
	end
	if HotList.running(player) then
		return false, "Deliver the hot car first."
	end
	if player:GetAttribute("Mission") then
		return false, "Finish your mission first."
	end
	if os.clock() - (lastSwitch[player] or -99) < 4 then
		return false, "One second."
	end
	lastSwitch[player] = os.clock()
	Vehicles.remove(Vehicles.out(player))
	Crews.set(player, team, true)
	Net.all("News", player.DisplayName .. " joined the " .. Teams.list[team].name, player.UserId)
	return true
end

-- A team vehicle, handed out in the yard when you are close to it, otherwise at the kerb
local function teamCar(player: Player, index: number)
	local team = player:GetAttribute("Team")
	local list = team and Teams.list[team].vehicles
	local pick = list and list[math.floor(index)]
	if not pick then
		return false, "That did not work."
	end
	if Economy.level(player, team) < pick.level then
		return false, "Unlocks at level " .. pick.level .. "."
	end
	local left = 8 - (os.clock() - (lastCar[player] or -99))
	if left > 0 then
		return false, "Ready in " .. math.ceil(left) .. "s."
	end
	local pos = Vehicles.position(player)
	if not pos then
		return false, "Not right now."
	end
	local cf = nil
	local best = 170
	for _, s in Spots[team:lower()] or {} do
		local at = V3(s[1], s[2], s[3])
		local d = Util.dist2(at, pos)
		if d < best then
			local clear = true
			for _, m in Vehicles.folder:GetChildren() do
				if m:IsA("Model") and m.PrimaryPart and Util.dist2(m.PrimaryPart.Position, at) < 15 then
					clear = false
				end
			end
			if clear then
				best = d
				cf = CFrame.new(at) * CFrame.Angles(0, math.rad(s[4]), 0)
			end
		end
	end
	cf = cf or Vehicles.roadside(pos, 32)
	if not cf then
		return false, "Get closer to a road first."
	end
	lastCar[player] = os.clock()
	local t = Teams.list[team]
	local look = table.clone(t.look or {})
	look.paint = pick.paint or look.paint
	look.accent = pick.accent
	look.plate = team == "Police" and "COUNTY" or team == "Rescue" and "RES 18" or "TOW 18"
	local boost = team == "Tow" and pick.level >= 5 and 1.1 or 1
	local model = Vehicles.spawn({ id = pick.id, cf = cf, kind = "team", owner = player, title = pick.name, look = look, livery = look.livery, bar = look.bar, boost = boost })
	model:SetAttribute("Team", team)
	Vehicles.setOut(player, model)
	task.wait(0.2)
	Vehicles.sit(player, model, "DriverSeat")
	return true
end

function Crews.knockedOut(player: Player)
	wakeAt[player] = "hospital"
end

local diedAt: { [Player]: Vector3 } = {}

-- Puts a player behind a wheel. how is "garage" for home, otherwise it is where they were.
local function wake(player: Player, how: string?)
	local data = Data.get(player)
	local n = Garages.number(player)
	local front = n and Garages.front(n) or CFrame.new(210, 0.3, 40)
	local team = player:GetAttribute("Team")
	if home[team] then
		Heat.move(player, home[team])
		return
	end
	if not data or next(data.cars) == nil then
		Heat.move(player, front * CFrame.new(-16, 0.6, 0))
		return
	end
	local hot = HotList.car(player)
	local last = diedAt[player]
	diedAt[player] = nil
	player:SetAttribute("Moving", true)
	local model, cf
	if hot then
		cf = Vehicles.roadside(hot.PrimaryPart.Position) or hot.PrimaryPart.CFrame
		if (hot:GetAttribute("Hp") or 100) < 60 then
			Vehicles.fix(hot, 60)
		end
		model = hot
	else
		cf = how ~= "garage" and last and Vehicles.roadside(last) or front
	end
	Heat.move(player, cf * CFrame.new(-10, 0.6, 0))
	if hot and hot.PrimaryPart then
		Vehicles.place(hot, cf)
	else
		model = Vehicles.summon(player, data.cars[data.current] and data.current or next(data.cars), cf)
	end
	task.wait(0.6)
	if model and model.Parent and player.Parent then
		Vehicles.sit(player, model, "DriverSeat")
	end
	player:SetAttribute("Moving", nil)
end

local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid
	if not hum then
		return
	end
	local function group(p)
		if p:IsA("BasePart") then
			p.CollisionGroup = "People"
		end
	end
	for _, p in char:GetDescendants() do
		group(p)
	end
	char.DescendantAdded:Connect(group)
	hum.WalkSpeed = 18
	task.wait()
	wakeAt[player] = nil
	Crews.equip(player)
	-- the garage number arrives a moment after the save
	local t = os.clock()
	while not Garages.number(player) and os.clock() - t < 5 do
		task.wait(0.1)
	end
	if char.Parent then
		wake(player)
	end
end

function Crews.start()
	for _, id in Teams.order do
		local t = Teams.list[id]
		local obj = TeamService:FindFirstChild(t.name) or Instance.new("Team")
		obj.Name = t.name
		obj.TeamColor = BrickColor.new(t.color)
		obj.AutoAssignable = false
		obj.Parent = TeamService
		teamObjects[id] = obj
	end
	Players.CharacterAutoLoads = false
	Heat.wake = wake
	Net.on("Home", {}, 0.2, function(player)
		if Heat.get(player) > 0 then
			return false, "Lose the cops first."
		end
		if HotList.running(player) then
			return false, "Deliver the hot car first."
		end
		if player:GetAttribute("Mission") then
			return false, "Finish your mission first."
		end
		task.spawn(wake, player, "garage")
		return true
	end)
	Data.onLoaded(function(player)
		Crews.set(player, "Street")
		player:GetAttributeChangedSignal("Level"):Connect(function()
			Crews.equip(player) -- a new level can mean new gear
		end)
		player.CharacterAdded:Connect(function(char)
			-- first of all: somebody can go down again while the map around them is still loading
			local hum = char:WaitForChild("Humanoid", 10)
			if hum then
				hum.Died:Once(function()
					diedAt[player] = Vehicles.position(player) or char.PrimaryPart and char.PrimaryPart.Position
					Heat.fell(player)
					task.wait(3.2)
					if player.Parent then
						player:LoadCharacterAsync()
					end
				end)
			end
			onCharacter(player, char)
		end)
		player:LoadCharacterAsync()
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCar[player], lastSwitch[player], wakeAt[player], diedAt[player], away[player] = nil, nil, nil, nil, nil
	end)

	Net.on("Team", { "string" }, 1, switch)
	Net.on("TeamCar", { "number" }, 1, teamCar)
	Net.on("BuyGun", { "string" }, 2, function(player, id)
		local info = Gear.list[id]
		local data = Data.get(player)
		if not data or not table.find(Gear.shop, id) or data.guns[id] then
			return false, "That did not work."
		end
		if player:GetAttribute("Team") ~= "Street" then
			return false, "Your team brings its own gear."
		end
		local pos = Vehicles.position(player)
		local near = false
		for _, pad in CollectionService:GetTagged("GunPad") do
			near = near or pos ~= nil and Util.dist2(pos, pad.Position) < 45
		end
		if not near then
			return false, "Come to The Loadout to buy that."
		end
		if Economy.level(player, "Street") < info.level then
			return false, "Unlocks at street level " .. info.level .. "."
		end
		if not Economy.spend(player, info.price) then
			return false, "You need " .. Util.short(info.price) .. "."
		end
		data.guns[id] = true
		Data.touch(player, "guns")
		Crews.equip(player)
		return true
	end)
end

return Crews
