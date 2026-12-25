--[[
	Store: game passes, cash packs and badges. Roblox is the record of who owns a pass, so passes are never saved.
	A cash pack only counts as paid out once the save with its receipt has really landed.
]]
local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Cars = require(ReplicatedStorage.Shared.Cars)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)

local Store = {}
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted

-- Party Time runs for the whole server, as long as the longest one that belongs to somebody here. It is also in the
-- buyer's save, so it goes on after a restart or on another server
local function party()
	local left, by = 0, ""
	for _, p in Players:GetPlayers() do
		local data = Data.get(p)
		local mine = data and data.party - os.time() or 0
		if mine > left then
			left, by = mine, p.DisplayName
		end
	end
	local now = workspace:GetServerTimeNow()
	if left > 0 and now + left > (workspace:GetAttribute("PartyUntil") or 0) + 2 then
		workspace:SetAttribute("PartyBy", by)
		workspace:SetAttribute("PartyUntil", now + left)
	end
end

-- hands out what was bought. Nothing in here may yield: it goes into the same save as the receipt
local function grant(player: Player, data: any, product: any)
	if product.party then
		data.party = math.max(os.time(), data.party) + product.party
		Data.touch(player, "party")
	end
	if product.finish then
		data.finishes[product.finish] = true
		Data.touch(player, "finishes")
	end
	if product.once then
		data.once[product.key] = true
		Data.touch(player, "once")
	end
	if product.cash then
		Economy.give(player, product.cash, product.name, true)
	end
end

local function receipt(info): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local product = nil
	for _, p in Config.Products do
		if p.id ~= 0 and p.id == info.ProductId then
			product = p
		end
	end
	if not player or not product then
		return NOT_YET
	end
	local t = os.clock()
	while player.Parent and not Data.get(player) and os.clock() - t < 20 do
		task.wait(0.5)
	end
	local data = Data.get(player)
	if not data then
		return NOT_YET
	end
	local id = tostring(info.PurchaseId)
	if not table.find(data.receipts, id) then
		-- cash and receipt go into the same save, with nothing that yields in between
		table.insert(data.receipts, id)
		while #data.receipts > 100 do
			table.remove(data.receipts, 1)
		end
		grant(player, data, product)
		Net.send(player, "Bought", product.key)
		if product.party then
			party()
			Net.all("News", player.DisplayName .. " started PARTY TIME: double job cash for everybody!", player.UserId)
		end
	end
	return Data.save(player) and GRANTED or NOT_YET
end
Store.receipt = receipt

-- true, false, or nil when Roblox does not answer
local function owns(player: Player, id: number): boolean?
	local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
	return if ok then has else nil
end

local function setPass(player: Player, key: string, owned: boolean)
	player:SetAttribute("Pass" .. key, owned or nil)
	if owned then
		Garages.redraw(player)
	end
end

function Store.badge(player: Player, name: string)
	local data, id = Data.get(player), Config.Badges[name]
	if not data or not id or id == 0 or data.badges[name] then
		return
	end
	-- one try a minute, so a badge that will not go through does not fill the log
	local key = "Badge" .. name
	if os.clock() - (player:GetAttribute(key) or -99) < 60 then
		return
	end
	player:SetAttribute(key, os.clock())
	local ok, given = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, id)
	if ok and not given then
		-- Roblox says no when somebody has it already
		ok, given = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, id)
	end
	if ok and given then
		data.badges[name] = true
	end
end

local function milestones(player: Player)
	local data = Data.get(player)
	if not data then
		return
	end
	Store.badge(player, "Welcome")
	if data.stats.boosted > 0 then
		Store.badge(player, "FirstBoost")
	end
	if data.stats.calls + data.stats.towed > 0 then
		Store.badge(player, "OnDuty")
	end
	for _, car in data.cars do
		if Cars.get(car.id).class == "S" then
			Store.badge(player, "ClassS")
			break
		end
	end
end

local function watchHeat(player: Player)
	local peak = 0
	player:GetAttributeChangedSignal("Heat"):Connect(function()
		local heat = player:GetAttribute("Heat") or 0
		if heat > 0 then
			peak = math.max(peak, heat)
			return
		end
		local was = peak
		peak = 0
		local data = Data.get(player)
		if was < 5 or not data then
			return
		end
		-- a bust or a trip to the hospital also ends the chase, but is no getaway
		local busted = data.stats.busted
		task.wait(1.5)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and data.stats.busted == busted then
			Store.badge(player, "FiveStar")
		end
	end)
end

-- Asks Roblox until it answers. A hiccup must not take a pass away from somebody who paid for it
local function check(player: Player, key: string, id: number)
	local wait = 2
	while player.Parent do
		local has = owns(player, id)
		if has ~= nil then
			if has then
				setPass(player, key, true)
			end
			player:SetAttribute("Checked" .. key, true) -- from now on it is certain (Away waits for that)
			return
		end
		task.wait(wait)
		wait = math.min(wait * 2, 60)
	end
end

function Store.start()
	MarketplaceService.ProcessReceipt = receipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		if not bought then
			return
		end
		for key, pass in Config.Passes do
			if pass.id == id and pass.id ~= 0 and not player:GetAttribute("Pass" .. key) then
				-- a cheater's device can send this message without paying, so Roblox has to confirm it
				for try = 1, 6 do
					if owns(player, pass.id) or RunService:IsStudio() then
						setPass(player, key, true)
						Net.send(player, "Bought", key)
						break
					end
					task.wait(try)
				end
			end
		end
	end)
	Data.onLoaded(function(player)
		watchHeat(player)
		party()
		for key, pass in Config.Passes do
			if pass.id ~= 0 then
				task.spawn(check, player, key, pass.id)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				task.spawn(milestones, player)
			end
		end
	end)
end

return Store
