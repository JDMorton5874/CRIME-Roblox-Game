--[[
	Net: one door between client and server.
	Clients only ever say what they want to do. The server checks the shape of every message,
	limits how often it may arrive, and works out prices and rewards on its own.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = ReplicatedStorage:WaitForChild("Remotes")
local event = folder:WaitForChild("Event") :: RemoteEvent
local fast = folder:WaitForChild("Fast") :: UnreliableRemoteEvent
local ask = folder:WaitForChild("Ask") :: RemoteFunction

local Net = {}
local handlers = {}

if RunService:IsServer() then
	local budget: { [Player]: { [string]: { n: number, t: number } } } = {}

	local function allowed(player, name, h)
		local mine = budget[player]
		if not mine then
			mine = {}
			budget[player] = mine
		end
		local b = mine[name]
		local now = os.clock()
		if not b then
			b = { n = h.burst, t = now }
			mine[name] = b
		end
		b.n = math.min(h.burst, b.n + (now - b.t) * h.rate)
		b.t = now
		if b.n < 1 then
			return false
		end
		b.n -= 1
		return true
	end

	local function good(types, args)
		for i, want in types do
			local v = args[i]
			local optional = want:sub(-1) == "?"
			local kind = optional and want:sub(1, -2) or want
			if v == nil then
				if not optional then
					return false
				end
			elseif typeof(v) ~= kind then
				return false
			elseif kind == "number" and (v ~= v or math.abs(v) > 1e12) then
				return false
			elseif kind == "string" and #v > 120 then
				return false
			elseif kind == "Vector3" and (v ~= v or v.Magnitude > 1e5) then
				return false
			end
		end
		return #args <= #types
	end

	-- types is a list such as { "string", "number?" }. rate is messages per second.
	function Net.on(name: string, types: { string }, rate: number, fn: (Player, ...any) -> ...any)
		handlers[name] = { types = types, rate = rate, burst = math.max(3, rate * 2), fn = fn }
	end

	local function receive(player, name, ...)
		if type(name) ~= "string" then
			return nil
		end
		local h = handlers[name]
		if not h or not allowed(player, name, h) then
			return nil
		end
		local args = table.pack(...)
		local list = {}
		for i = 1, args.n do
			list[i] = args[i]
		end
		if args.n > #h.types or not good(h.types, list) then
			return nil
		end
		return h.fn(player, ...)
	end

	event.OnServerEvent:Connect(receive)
	fast.OnServerEvent:Connect(receive)
	ask.OnServerInvoke = receive

	Players.PlayerRemoving:Connect(function(p)
		budget[p] = nil
	end)

	function Net.send(player: Player, name: string, ...)
		event:FireClient(player, name, ...)
	end
	function Net.all(name: string, ...)
		event:FireAllClients(name, ...)
	end
	function Net.near(pos: Vector3, range: number, name: string, ...)
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character.PrimaryPart
			if root and (root.Position - pos).Magnitude < range then
				fast:FireClient(p, name, ...)
			end
		end
	end
else
	local waiting = {}

	function Net.on(name: string, fn: (...any) -> ())
		handlers[name] = handlers[name] or {}
		table.insert(handlers[name], fn)
		-- replay anything that arrived before this part of the game was ready
		if waiting[name] then
			for _, args in waiting[name] do
				task.spawn(fn, table.unpack(args, 1, args.n))
			end
			waiting[name] = nil
		end
	end

	local function receive(name, ...)
		local list = handlers[name]
		if not list then
			waiting[name] = waiting[name] or {}
			if #waiting[name] < 40 then
				table.insert(waiting[name], table.pack(...))
			end
			return
		end
		for _, fn in list do
			task.spawn(fn, ...)
		end
	end
	event.OnClientEvent:Connect(receive)
	fast.OnClientEvent:Connect(receive)

	function Net.send(name: string, ...)
		event:FireServer(name, ...)
	end
	function Net.quick(name: string, ...)
		fast:FireServer(name, ...)
	end
	function Net.ask(name: string, ...): ...any
		local args = table.pack(...)
		local ok, a, b, c = pcall(function()
			return ask:InvokeServer(name, table.unpack(args, 1, args.n))
		end)
		if ok then
			return a, b, c
		end
		return nil
	end
end

return Net
