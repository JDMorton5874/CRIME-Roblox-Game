--[[
	Data: loads, keeps and saves every player's progress.
	One save per user id. A lock stops two servers from writing the same save, and a save that
	failed to load is never written back. In Studio, set the workspace attribute DisableSaving
	to play without touching real saves.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local Data = {}
local LEASE = 240
local AUTOSAVE = 90
local testing = RunService:IsStudio() and workspace:GetAttribute("DisableSaving") == true
local session = HttpService:GenerateGUID(false)
local store = nil
if not testing then
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore("County_v1")
	end)
	store = ok and res or nil
end

local profiles = {}
local onLoaded, onLeaving = {}, {}

-- What a brand new player starts with
local function fresh()
	return {
		v = 1,
		cash = Config.StartCash,
		earned = 0,
		cars = {}, -- [uid] = { id, paint, finish, rim, glow, plate, engine, grip, brakes }
		next = 1,
		current = "",
		bays = Config.StartBays,
		display = {}, -- [bay number as text] = uid
		prints = {},
		finishes = { Gloss = true, Metallic = true, Satin = true, Matte = true },
		xp = { Street = 0, Police = 0, Rescue = 0, Tow = 0 },
		guns = {},
		stats = { boosted = 0, busts = 0, busted = 0, calls = 0, towed = 0, best = 0 },
		medals = {},
		daily = { day = 0, streak = 0 },
		codes = {},
		receipts = {}, -- newest purchase ids, so nothing is ever handed out twice
		badges = {},
		settings = {},
		tut = 0,
		seen = 0,
		played = 0,
	}
end

-- adds fields that newer versions of the game introduced
local function fill(into, from)
	for k, v in from do
		if into[k] == nil then
			into[k] = v
		elseif type(v) == "table" and type(into[k]) == "table" and next(v) ~= nil and type(next(v)) == "string" then
			fill(into[k], v)
		end
	end
end

local function key(player)
	return "u" .. player.UserId
end

local function open(player)
	if not store then
		return true, nil
	end
	for try = 1, 7 do
		if not player.Parent then
			return false, "left"
		end
		local locked, saved = false, nil
		local ok, err = pcall(function()
			store:UpdateAsync(key(player), function(old)
				local rec = old or {}
				local l = rec.lock
				if l and l.id ~= session and os.time() - (l.t or 0) < LEASE then
					locked = true
					return nil
				end
				locked = false
				saved = rec.data
				rec.lock = { id = session, t = os.time() }
				return rec, { player.UserId }
			end)
		end)
		if ok and not locked then
			return true, saved
		end
		if not ok then
			warn("[Data] load failed, try", try, err)
		end
		task.wait(ok and 5 or 2 * try)
	end
	return false, "busy"
end

local function write(player, profile, release)
	if testing or not store or not profile.loaded then
		return true
	end
	profile.data.seen = os.time()
	local copy = profile.data
	local mine = false
	local ok, err = pcall(function()
		store:UpdateAsync(key(player), function(old)
			local rec = old or {}
			mine = not (rec.lock and rec.lock.id ~= session)
			if not mine then
				return nil
			end
			rec.data = copy
			rec.lock = not release and { id = session, t = os.time() } or nil
			return rec, { player.UserId }
		end)
	end)
	if not ok then
		warn("[Data] save failed for", player.UserId, err)
	end
	return ok and mine
end

local function join(player)
	if profiles[player] then
		return
	end
	local profile = { loaded = false, dirty = {}, joined = os.clock() }
	profiles[player] = profile
	local ok, saved = open(player)
	if not player.Parent then
		profiles[player] = nil
		return
	end
	if not ok then
		player:Kick("Your save is still open in another server. Please try again in a minute, nothing is lost.")
		return
	end
	local data = saved or fresh()
	fill(data, fresh())
	profile.data = data
	profile.loaded = true
	Net.send(player, "State", data)
	for _, fn in onLoaded do
		task.spawn(fn, player, data)
	end
end

local function leave(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if profile.loaded then
		profile.data.played += math.floor(os.clock() - profile.joined)
		for _, fn in onLeaving do
			local ok, err = pcall(fn, player, profile.data)
			if not ok then
				warn("[Data] leaving", err)
			end
		end
	end
	profiles[player] = nil
	if profile.loaded then
		write(player, profile, true)
	end
end

function Data.get(player: Player): any
	local p = profiles[player]
	return p and p.loaded and p.data or nil
end

-- Tells the client that these parts of its save changed. Sent in one go a few times a second.
function Data.touch(player: Player, ...: string)
	local p = profiles[player]
	if p then
		for _, k in { ... } do
			p.dirty[k] = true
		end
	end
end

function Data.onLoaded(fn: (Player, any) -> ())
	table.insert(onLoaded, fn)
	for player, p in profiles do
		if p.loaded then
			task.spawn(fn, player, p.data)
		end
	end
end
function Data.onLeaving(fn: (Player, any) -> ())
	table.insert(onLeaving, fn)
end
function Data.save(player: Player): boolean
	local p = profiles[player]
	return p ~= nil and p.loaded and write(player, p, false)
end

function Data.start()
	if testing then
		warn("[Data] DisableSaving is on: nothing will be saved")
	end
	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(leave)
	for _, p in Players:GetPlayers() do
		task.spawn(join, p)
	end
	task.spawn(function()
		while true do
			task.wait(0.12)
			for player, p in profiles do
				if p.loaded and next(p.dirty) then
					local patch = {}
					for k in p.dirty do
						patch[k] = p.data[k]
					end
					p.dirty = {}
					Net.send(player, "State", patch)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player, p in profiles do
				if p.loaded then
					task.spawn(write, player, p, false)
					task.wait(0.3)
				end
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player in profiles do
			left += 1
			task.spawn(function()
				leave(player)
				left -= 1
			end)
		end
		local t = os.clock()
		while left > 0 and os.clock() - t < 25 do
			task.wait(0.1)
		end
	end)
end

return Data
