--[[
	Garages: one of the twelve garages for every player, the cars on show in it, the rent they earn,
	and everything you can do to a car you own: buy, paint, tune, sell.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Mastery = require(Shared.Mastery)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Opening = require(script.Parent.Opening)
local Vehicles = require(script.Parent.Vehicles)

local Garages = {}
local row = workspace:WaitForChild("Map"):WaitForChild("GarageRow")
local owner: { [number]: Player } = {}
local slot: { [Player]: number } = {}
local shown = {} -- [garage number][bay] = model
local busy = {} -- [garage number] = true while a hot car stands in it

local npcNames = { "BIG RICO", "AUNT JUNE", "THE TWINS", "DUSTY", "MR. EIGHTEEN", "LUCKY LOU", "SPARKY", "THE PROFESSOR", "GEARBOX GREG", "NIGHT OWL", "CAPTAIN CLUTCH", "MAMA MOTORS" }

local function garage(n: number): Model
	return row["Garage" .. n]
end

local function bayCF(n: number, b: number): CFrame
	local bay = garage(n):FindFirstChild("Bay" .. b) :: BasePart
	return bay.CFrame * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, math.rad(b % 2 == 1 and -90 or 90), 0)
end

-- A copy that only looks like a car
function Garages.dummy(id: string, look: any?, cf: CFrame, parent: Instance): Model
	local src = ReplicatedStorage.Assets.Cars[id]
	local m = src:Clone()
	Cars.paint(m, id, look)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = d.Name == "Root"
			if d.Name:match("^Light") or d.Name:match("^Blink") then
				d.Material = Enum.Material.SmoothPlastic
			end
		elseif d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("SpotLight") or d:IsA("Attachment") and d.Name ~= "Underglow" then
			d:Destroy()
		end
	end
	m.DriverSeat:Destroy()
	m.PassengerSeat:Destroy()
	m:PivotTo(cf * CFrame.new(0, m:GetAttribute("RootY"), 0))
	m.Name = "Show"
	m.Parent = parent
	return m
end

local function clear(n: number, b: number?)
	for k, m in shown[n] or {} do
		if not b or k == b then
			m:Destroy()
			shown[n][k] = nil
		end
	end
end

function Garages.rent(player: Player): number
	local data = Data.get(player)
	return (data and Mastery.rents(data) or 0) * (player:GetAttribute("PassRent") and 2 or 1)
end

function Garages.redraw(player: Player)
	if slot[player] then
		Garages.refresh(slot[player])
	end
end
local function signs(n: number)
	local g = garage(n)
	local player = owner[n]
	local label = g.NameSign.SurfaceGui.TextLabel
	local board = g.Board.SurfaceGui.TextLabel
	label.TextColor3 = player and player:GetAttribute("PassVip") and Color3.fromRGB(255, 196, 60) or Color3.fromRGB(255, 255, 255)
	if player then
		label.Text = string.upper(player.DisplayName) .. "'S GARAGE"
		board.Text = "RENT " .. Util.short(Garages.rent(player)) .. " A MINUTE"
	else
		label.Text = npcNames[n]
		board.Text = "PRIVATE COLLECTION"
	end
end

-- Redraws every bay of a garage from its owner's save
function Garages.refresh(n: number)
	clear(n)
	shown[n] = {}
	local player = owner[n]
	local data = player and Data.get(player)
	if data then
		for k, uid in data.display do
			local car = data.cars[uid]
			local b = tonumber(k)
			if car and b and b <= data.bays then
				shown[n][b] = Garages.dummy(car.id, car, bayCF(n, b), garage(n))
			end
		end
	else
		local rng = Random.new()
		for b = 1, 8 do
			if rng:NextNumber() < 0.45 then
				local c = Cars.sorted[rng:NextInteger(1, 9)]
				shown[n][b] = Garages.dummy(c.id, { paint = Cars.palette[rng:NextInteger(1, #Cars.palette)] }, bayCF(n, b), garage(n))
			end
		end
	end
	signs(n)
end

local due = {}
-- A change of the owner's. Several in a row are drawn once
local function soon(n: number)
	if due[n] then
		return
	end
	due[n] = true
	task.delay(0.6, function()
		due[n] = nil
		Garages.refresh(n)
	end)
end

-- A bay in a garage nobody owns, for the Hot List
function Garages.npcBay(): (CFrame?, number?)
	local free = {}
	for n = 1, 12 do
		if not owner[n] and not busy[n] then
			table.insert(free, n)
		end
	end
	if #free < 3 then
		return nil
	end
	local n = free[math.random(#free)]
	local b = math.random(1, 8)
	clear(n, b)
	busy[n] = true
	return bayCF(n, b), n
end
function Garages.release(n: number)
	busy[n] = nil
end

function Garages.inside(player: Player): boolean
	local n = slot[player]
	local pos = Vehicles.position(player)
	if not n or not pos then
		return false
	end
	local zone = garage(n).Zone :: BasePart
	local p = zone.CFrame:PointToObjectSpace(pos)
	return math.abs(p.X) < zone.Size.X / 2 + 4 and math.abs(p.Z) < zone.Size.Z / 2 + 30
end

-- Where a car waits when it is brought out: on the street in front of the door
function Garages.front(n: number): CFrame
	return Map.garage(n) * CFrame.new(0, 0.05, -22) * CFrame.Angles(0, math.rad(-90), 0)
end
function Garages.number(player: Player): number?
	return slot[player]
end

-- -------------------------------------------------------------- cars

local letters = "ABCDEFGHJKLMNPRSTUVWXYZ"
local function newPlate(): string
	local s = ""
	for _ = 1, 3 do
		local i = math.random(#letters)
		s ..= letters:sub(i, i)
	end
	return s .. " " .. math.random(1000, 9999)
end

function Garages.addCar(player: Player, id: string, look: any?): string?
	local data = Data.get(player)
	if not data then
		return nil
	end
	local uid = "c" .. data.next
	data.next += 1
	local car = { id = id, finish = look and look.finish or "Gloss", paint = (look and look.paint or Cars.get(id).paint):ToHex(), plate = newPlate(), engine = 0, grip = 0, brakes = 0 }
	data.cars[uid] = car
	for b = 1, data.bays do
		if not data.display[tostring(b)] then
			data.display[tostring(b)] = uid
			break
		end
	end
	if data.current == "" then
		data.current = uid
	end
	Data.touch(player, "cars", "display", "current", "next")
	if slot[player] then
		soon(slot[player])
	end
	return uid
end

function Garages.price(player: Player, id: string): number
	local data = Data.get(player)
	local info = Cars.get(id)
	local have = data and data.prints[id] or 0
	local full = have >= Config.Classes[info.class].prints
	return math.floor(info.price * (full and 1 - Config.PrintDiscount or 1))
end

local function outModel(player, uid): Model?
	local m = Vehicles.out(player)
	return m and m:GetAttribute("Uid") == uid and m or nil
end

local lookPrice = { paint = 300, finish = 1500, rim = 500, glow = 2500, plate = 1000, smoke = 0, flame = 0 }

local function setLook(player, uid, field, value)
	local data = Data.get(player)
	local car = data and data.cars[uid]
	if not car or not lookPrice[field] then
		return false, "That did not work."
	end
	local custom = player:GetAttribute("PassCustom") == true
	local price = (custom and field ~= "plate") and 0 or lookPrice[field]
	if (field == "smoke" or field == "flame") and not custom then
		return false, "That comes with the Custom Shop pass."
	end
	if field == "finish" then
		if not Cars.finishes[value] or not (data.finishes[value] or custom) then
			return false, "Deliver a hot car with this finish to unlock it."
		end
	elseif field == "plate" then
		value = value:upper():gsub("[^%w %-]", ""):sub(1, 8)
		if #value < 1 then
			return false, "Use letters and numbers."
		end
	elseif value == "" and (field == "glow" or field == "smoke" or field == "flame") then
		value = nil
	elseif not value:match("^%x%x%x%x%x%x$") then
		return false, "That did not work."
	end
	if car[field] == value then
		return true
	end
	if data.cash < price then
		return false, "You need " .. Util.short(price) .. "."
	end
	if field == "plate" then
		local ok, clean = pcall(function()
			return TextService:FilterStringAsync(value, player.UserId):GetNonChatStringForBroadcastAsync()
		end)
		if not ok then
			return false, "The plate office is closed. Try again in a minute."
		end
		if clean ~= value then
			return false, "The plate office said no to that one."
		end
		data = Data.get(player)
		car = data and data.cars[uid]
		if not car then
			return false, "That did not work."
		end
	end
	if not Economy.spend(player, price) then
		return false, "Not enough cash."
	end
	car[field] = value
	Data.touch(player, "cars")
	local m = outModel(player, uid)
	if m then
		Cars.paint(m, car.id, car)
	end
	if slot[player] then
		soon(slot[player])
	end
	return true
end

local function tune(player, uid, part)
	local data = Data.get(player)
	local car = data and data.cars[uid]
	if not car or not Config.TuneGain[part] then
		return false, "That did not work."
	end
	local stage = (car[part] or 0) + 1
	if stage > #Config.TuneCost then
		return false, "Already as good as it gets."
	elseif stage == #Config.TuneCost and Mastery.of(data, car.id) < Mastery.RaceParts then
		return false, "Race parts need mastery level " .. Mastery.RaceParts .. " with this car."
	end
	local cost = math.floor(Cars.get(car.id).price * Config.TuneCost[stage])
	if not Economy.spend(player, cost) then
		return false, "You need " .. Util.short(cost) .. "."
	end
	car[part] = stage
	Data.touch(player, "cars")
	local m = outModel(player, uid)
	if m then
		for k, v in Vehicles.stats(car.id, car) do
			m:SetAttribute(k, v)
		end
	end
	return true
end

local function display(player, uid, bay)
	local data = Data.get(player)
	if not data or not data.cars[uid] then
		return false, "That did not work."
	end
	local b = math.floor(bay)
	if b < 0 or b > data.bays then
		return false, "That bay is still closed."
	end
	for k, u in data.display do
		if u == uid then
			data.display[k] = nil
		end
	end
	if b > 0 then
		data.display[tostring(b)] = uid
	end
	Data.touch(player, "display")
	if slot[player] then
		soon(slot[player])
	end
	return true
end

-- ------------------------------------------------------------ start

local function assign(player)
	local free, clean = {}, {}
	for n = 1, 12 do
		if not owner[n] then
			table.insert(free, n)
			if not busy[n] then
				table.insert(clean, n)
			end
		end
	end
	local list = #clean > 0 and clean or free
	if #list == 0 then
		return
	end
	local n = list[math.random(#list)]
	owner[n] = player
	slot[player] = n
	player:SetAttribute("Garage", n)
	Garages.refresh(n)
end

function Garages.start()
	for n = 1, 12 do
		shown[n] = {}
		Garages.refresh(n)
	end
	Data.onLoaded(function(player, data)
		assign(player)
		-- rent for the time away. Double Rent counts for it too, so first wait until Roblox has said who owns it
		local seen, t = data.seen, os.clock()
		while seen > 0 and not player:GetAttribute("PassesChecked") and os.clock() - t < 15 do
			task.wait(0.2)
		end
		if seen > 0 and Data.get(player) == data then
			local minutes = math.clamp((os.time() - seen) / 60, 0, Config.OfflineHours * 60)
			local pay = math.floor(minutes * Garages.rent(player) * Config.OfflineShare)
			if minutes >= 5 and pay > 0 then
				data.seen = os.time()
				Economy.give(player, pay, "Rent while you were away")
				Net.send(player, "Away", pay, math.floor(minutes))
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local n = slot[player]
		slot[player] = nil
		if n then
			owner[n] = nil
			task.delay(1, Garages.refresh, n)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(60)
			for player, n in slot do
				local r = Garages.rent(player)
				if r > 0 then
					Economy.give(player, r, "Rent")
				end
				signs(n)
			end
		end
	end)
	-- cars brought into their owner's garage are repaired
	task.spawn(function()
		while true do
			task.wait(1)
			for player in slot do
				local m = Vehicles.of(player)
				if m and ((m:GetAttribute("Hp") or 100) < 100 or m:GetAttribute("Dents")) and m:GetAttribute("Kind") == "own" and Garages.inside(player) then
					Vehicles.fix(m)
					Net.send(player, "Toast", "Good as new.", "good")
				end
			end
		end
	end)

	Net.on("Starter", { "string" }, 1, function(player, id)
		local data = Data.get(player)
		if not data or next(data.cars) or not table.find(Cars.starters, id) then
			return false
		end
		Opening.expect(player)
		local uid = Garages.addCar(player, id)
		-- straight into the getaway, no walking and no reading
		local at = Opening.place()
		pcall(function()
			player:RequestStreamAroundAsync(at.Position, 4)
		end)
		local model = Vehicles.summon(player, uid, at)
		if model then
			task.wait(0.2)
			Vehicles.sit(player, model, "DriverSeat")
			Opening.begin(player)
		else
			Opening.cancel(player)
			data.tut = 1
			Data.touch(player, "tut")
		end
		return true
	end)
	Net.on("Buy", { "string" }, 2, function(player, id)
		local info = Cars.get(id)
		local data = Data.get(player)
		if not data or not info or info.hidden then
			return false, "That did not work."
		end
		local count = 0
		for _ in data.cars do
			count += 1
		end
		if count >= 60 then
			return false, "Your collection is full. Sell something first."
		end
		local cost = Garages.price(player, id)
		if not Economy.spend(player, cost) then
			return false, "You need " .. Util.short(cost - data.cash) .. " more."
		end
		local uid = Garages.addCar(player, id)
		Net.send(player, "NewCar", id, uid)
		return true, uid
	end)
	Net.on("Sell", { "string" }, 1, function(player, uid)
		local data = Data.get(player)
		local car = data and data.cars[uid]
		if not car then
			return false, "That did not work."
		end
		local count = 0
		for _ in data.cars do
			count += 1
		end
		if count <= 1 then
			return false, "You need at least one car."
		end
		local m = outModel(player, uid)
		if m then
			Vehicles.remove(m)
		end
		data.cars[uid] = nil
		for k, u in data.display do
			if u == uid then
				data.display[k] = nil
			end
		end
		if data.current == uid then
			data.current = next(data.cars) or ""
		end
		Data.touch(player, "cars", "display", "current")
		Economy.give(player, Cars.get(car.id).price * 0.5, "Sold")
		if slot[player] then
			soon(slot[player])
		end
		return true
	end)
	Net.on("Look", { "string", "string", "string" }, 3, setLook)
	Net.on("Tune", { "string", "string" }, 3, tune)
	Net.on("Display", { "string", "number" }, 4, display)
	Net.on("BuyBay", {}, 1, function(player)
		local data = Data.get(player)
		local cost = data and Config.BayPrices[data.bays + 1]
		if not cost then
			return false, "Every bay is open."
		end
		if not Economy.spend(player, cost) then
			return false, "You need " .. Util.short(cost) .. "."
		end
		data.bays += 1
		Data.touch(player, "bays")
		return true
	end)
end

return Garages
