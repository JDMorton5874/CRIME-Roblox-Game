--[[
	Store: game passes, cash packs and badges. Roblox is the record of who owns a pass, so passes are never saved.
	A cash pack only counts as paid out once the save with its receipt has really landed.
]]
local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cars = require(ReplicatedStorage.Shared.Cars)
local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)

local Store = {}
local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted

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
		Economy.give(player, product.cash, product.name)
	end
	return Data.save(player) and GRANTED or NOT_YET
end
Store.receipt = receipt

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

function Store.start()
	MarketplaceService.ProcessReceipt = receipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, bought)
		for key, pass in Config.Passes do
			if bought and pass.id == id then
				setPass(player, key, true)
			end
		end
	end)
	Data.onLoaded(function(player)
		watchHeat(player)
		for key, pass in Config.Passes do
			if pass.id ~= 0 then
				for try = 1, 3 do
					local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
					if ok then
						if has then
							setPass(player, key, true)
						end
						break
					end
					task.wait(2 * try)
				end
			end
		end
		player:SetAttribute("PassesChecked", true) -- Garages waits for this before it pays the rent for the time away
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
