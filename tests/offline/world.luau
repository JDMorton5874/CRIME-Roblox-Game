-- A tiny Roblox: a clock that jumps, coroutines, signals, players, and a save server with real UpdateAsync manners.
local SOURCE = {}
local now, queue = 1000, {}
local real = os
local function push(at, co, ...)
	table.insert(queue, { at = at, co = co, args = table.pack(...), n = #queue })
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("ERROR " .. tostring(err) .. "\n" .. debug.traceback(co))
		print("FAILED: a script stopped with an error")
	end
end
local task = {}
function task.wait(s)
	push(now + (s or 0.03), coroutine.running())
	local t = now
	coroutine.yield()
	return now - t
end
function task.spawn(f, ...)
	local co = type(f) == "thread" and f or coroutine.create(f)
	resume(co, ...)
	return co
end
function task.defer(f, ...)
	push(now, coroutine.create(f), ...)
end
function task.delay(s, f, ...)
	push(now + s, coroutine.create(f), ...)
end
local function pass(seconds) -- lets the world run on
	local stop = now + seconds
	while true do
		local best
		for i, q in queue do
			if q.at <= stop and (not best or q.at < queue[best].at) then
				best = i
			end
		end
		if not best then
			break
		end
		local q = table.remove(queue, best)
		now = math.max(now, q.at)
		resume(q.co, table.unpack(q.args, 1, q.args.n))
	end
	now = stop
end
local os = { clock = function() return now end, time = function() return math.floor(now) + 1700000000 end }

local function signal()
	local s = { list = {} }
	function s:Connect(f)
		table.insert(s.list, f)
	end
	function s:Fire(...)
		for _, f in s.list do
			task.spawn(f, ...)
		end
	end
	return s
end
local function copy(v) -- what a save server gives back: plain data, never the same table
	if type(v) ~= "table" then
		assert(type(v) ~= "function" and type(v) ~= "userdata" and type(v) ~= "thread", "cannot be saved")
		assert(type(v) ~= "number" or v == v and math.abs(v) ~= math.huge, "not a number that can be saved")
		return v
	end
	local t = {}
	for k, x in v do
		assert(type(k) == "string" or #v > 0, "a table with holes or odd keys cannot be saved")
		t[k] = copy(x)
	end
	return t
end
local Cloud = { records = {}, down = false, slow = 0.1, writes = 0, lose = 0 }
function Cloud:UpdateAsync(key, fn)
	task.wait(Cloud.slow)
	if Cloud.down then
		error("503 the save server does not answer")
	end
	-- Roblox may run the function twice when somebody else wrote in between
	fn(copy(Cloud.records[key]))
	local new = fn(copy(Cloud.records[key]))
	if new ~= nil then
		Cloud.records[key] = copy(new)
		Cloud.writes += 1
	end
	if Cloud.lose > 0 then
		Cloud.lose -= 1
		error("504 written, but the answer got lost")
	end
end

local function attributes(o)
	o.attr = o.attr or {}
	function o:GetAttribute(k) return o.attr[k] end
	function o:SetAttribute(k, v) o.attr[k] = v end
	function o:GetAttributeChangedSignal() return signal() end
	return o
end
local function newPlayer(id, name)
	local p = attributes({ UserId = id, DisplayName = name or "P" .. id, Name = name, Parent = true, kicked = nil })
	function p:Kick(why) p.kicked = why p.Parent = nil end
	function p:FindFirstChild(n) return p[n] end
	return p
end

-- One game server. Several can run at the same time on the same save server
local function server(o)
	local s = { sent = {}, awarded = {}, owned = o and o.owned or {}, list = {} }
	local Players = { PlayerAdded = signal(), PlayerRemoving = signal() }
	function Players:GetPlayers() return table.clone(s.list) end
	function Players:GetPlayerByUserId(id)
		for _, p in s.list do if p.UserId == id then return p end end
		return nil
	end
	local Market = { PromptGamePassPurchaseFinished = signal() }
	function Market.UserOwnsGamePassAsync(_, user, id) task.wait(0.05) if s.noPasses then error("503 no answer about passes") end return s.owned[user .. ":" .. id] == true end
	local services = {
		Players = Players, MarketplaceService = Market, HttpService = { GenerateGUID = function() return "server" .. tostring(s) end },
		RunService = { IsStudio = function() return false end }, DataStoreService = { GetDataStore = function() if Cloud.gone then error("no store") end return Cloud end },
		BadgeService = { AwardBadgeAsync = function() return true end, UserHasBadgeAsync = function() return true end },
		ReplicatedStorage = { Shared = setmetatable({}, { __index = function(_, k) return k end }) },
	}
	s.Players, s.Market = Players, Market
	local game = { GetService = function(_, n) return services[n] or error(n) end }
	function game:BindToClose(f) s.close = function() task.spawn(f) end end
	local workspace = attributes({ GetServerTimeNow = function() return now end })
	s.workspace = workspace
	local loaded = {}
	loaded.Net = { send = function(p, name, ...) table.insert(s.sent, { p, name, ... }) end, all = function(name, ...) table.insert(s.sent, { "all", name, ... }) end }
	loaded.S_Garages = { redraw = function() end }
	local Enum = setmetatable({ ProductPurchaseDecision = { NotProcessedYet = "NOT_YET", PurchaseGranted = "GRANTED" } }, { __index = function(_, k) return setmetatable({}, { __index = function(_, j) return j end }) end })
	local function make(...) return { ToHex = function() return "ffffff" end } end
	local Instance = { new = function(class)
		local i = { ClassName = class, kids = {} }
		return setmetatable(i, { __newindex = function(t, k, v)
			rawset(t, k, v)
			if k == "Parent" and type(v) == "table" then
				if v.kids then v.kids[t.Name] = t else v[t.Name] = t end
			end
		end, __index = { FindFirstChild = function(t, n) return t.kids[n] end } })
	end }
	local function need(name)
		if loaded[name] == nil then
			local prefix = name:sub(1, 2) == "S_" and "S_" or ""
			local script = { Parent = setmetatable({}, { __index = function(_, k) return prefix .. k end }) }
			loaded[name] = (SOURCE[name] or error("no source for " .. name))(game, workspace, script, need, task, os, function(...) table.insert(s.sent, { "warn", ... }) end, Enum, { fromRGB = make, fromHex = make }, {}, {}, Instance, Random)
		end
		return loaded[name]
	end
	s.need = need
	s.Data, s.Economy, s.Store, s.Config = need("S_Data"), need("S_Economy"), need("S_Store"), need("Config")
	for i, p in s.Config.Passes do if p.id == 0 then p.id = 900 + p.order end end
	for i, p in s.Config.Products do if p.id == 0 then p.id = 800 + i end end
	s.Store.start() s.Economy.start() need("S_Away").start() s.Data.start()
	function s.join(p) p.Parent = true table.insert(s.list, p) Players.PlayerAdded:Fire(p) end
	function s.leave(p) table.remove(s.list, table.find(s.list, p)) p.Parent = nil Players.PlayerRemoving:Fire(p) end
	function s.crash() s.dead = true for _, p in table.clone(s.list) do s.list = {} p.Parent = nil end end
	function s.buy(p, key, purchase)
		for _, q in s.Config.Products do
			if q.key == key then
				local r = "no answer"
				task.spawn(function() r = Market.ProcessReceipt({ PlayerId = p.UserId, ProductId = q.id, PurchaseId = purchase }) end)
				local t = now
				while r == "no answer" and now - t < 90 do pass(0.5) end
				return r
			end
		end
		error("no product " .. key)
	end
	return s
end
local good, bad = 0, 0
local function check(what, ok, more)
	if ok then good += 1 print("ok      " .. what) else bad += 1 print("FAILED  " .. what .. "  " .. tostring(more)) end
end
