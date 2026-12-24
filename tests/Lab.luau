--[[
	Lab: what every playtest starts with.
		Server:  return require(game.ServerStorage._Tests.Lab).server()
		Client:  for k, v in require(game.ReplicatedStorage.Lab).client("Vandal") do _G[k] = v end return _G.errs()
]]
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lab = {}

function Lab.server(): string
	task.wait(6)
	local T = game:GetService("ServerStorage")._Tests
	local t = T.TestServer:Clone()
	t.Parent = game:GetService("ServerScriptService")
	t.Enabled = true
	local b = T.TestBot:Clone()
	b.Parent = game.Players:GetPlayers()[1].PlayerGui
	b.Enabled = true
	T.Lab:Clone().Parent = RS
	task.wait(3)
	return tostring(game.ServerStorage.TestCtl:Invoke("level Street 6"))
end

-- Picks a first car, waits until the opening is over and hands out the car for the test
function Lab.client(car: string): { [string]: any }
	local me = game.Players.LocalPlayer
	local L = {}
	local ask, bot = RS:WaitForChild("TestAsk"), RS:WaitForChild("BotCtl")
	function L.S(c)
		return ask:InvokeServer(c)
	end
	function L.B(c)
		return bot:Invoke(c)
	end
	-- errors and warnings so far, each once
	function L.errs(): string
		local n, o = {}, {}
		for _, e in game:GetService("LogService"):GetLogHistory() do
			if e.messageType == Enum.MessageType.MessageError or e.messageType == Enum.MessageType.MessageWarning then
				local k = e.message:sub(1, 200)
				n[k] = (n[k] or 0) + 1
			end
		end
		for k, v in n do
			if not k:find("already gave out badgeId") then
				table.insert(o, v .. "x " .. k)
			end
		end
		return #o == 0 and "no errors" or table.concat(o, "\n")
	end
	function L.mine(): Model?
		for _, m in workspace.Vehicles:GetChildren() do
			if m:GetAttribute("Driver") == me.UserId then
				return m
			end
		end
		return nil
	end
	function L.mph(m): number
		return m.PrimaryPart.AssemblyLinearVelocity.Magnitude / 1.2
	end
	function L.dents(m): number
		local d = m:GetAttribute("Dents")
		return d and #d:split(";") or 0
	end
	function L.dummy(): Model?
		return workspace.Npc:FindFirstChild("Dummy")
	end
	-- free camera around a car: angle 0 is in front of it
	function L.shot(m: Model, angle: number, dist: number, high: number)
		local r = m.PrimaryPart
		local p = r.Position
		local dir = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(r.CFrame.LookVector)
		local e = p + dir * dist + Vector3.new(0, high, 0)
		return L.B(string.format("look %.1f %.1f %.1f %.1f %.1f %.1f", e.X, e.Y, e.Z, p.X, p.Y + 0.4, p.Z))
	end
	-- round and round through town
	function L.flee(mph: number?)
		return L.B("cruise " .. (mph or 80) .. " -280 -120 -400 -240 -520 0 -520 200 -640 240 -760 0 -880 -240 -1000 0 -880 240 -640 0 -400 0")
	end
	-- a chase with this many stars, looked at by one of the observers (watch or trace)
	function L.chase(stars: number, observer: string, secs: number, mph: number?): string
		L.S("heat 0")
		task.wait(0.5)
		L.S("tp -280 7 60 0")
		task.wait(1.5)
		L.S("heat " .. stars)
		L.flee(mph)
		local r = L.S(observer .. " " .. secs)
		local s = L.B("status")
		L.B("stop")
		return tostring(r) .. "\n" .. s
	end
	-- what happens every so many seconds while fn runs
	function L.log(every: number, line: () -> string, fn: () -> ()): string
		local out, t0 = {}, os.clock()
		local c = RunService.PostSimulation:Connect(function()
			if #out < (os.clock() - t0) / every then
				table.insert(out, string.format("%.2f ", os.clock() - t0) .. line())
			end
		end)
		fn()
		c:Disconnect()
		return table.concat(out, "\n")
	end

	L.B("ask Starter Pocket")
	local t = os.clock()
	while me:GetAttribute("Opening") ~= nil and os.clock() - t < 80 do
		task.wait(0.5)
	end
	L.opening = os.clock() - t
	L.S("tut 99")
	L.S("heat 0")
	L.S("cash 3000000")
	L.S("own " .. car)
	L.S("clock 12")
	task.wait(1)
	return L
end

return Lab
