-- MultiClient: does on a player's own device what the Multi script asks for.
local RS = game:GetService("ReplicatedStorage")
local me = game:GetService("Players").LocalPlayer
local go = RS:WaitForChild("MultiDo")
local function prompt(name)
	local root, best, bd = me.Character and me.Character.PrimaryPart, nil, 25
	for _, m in workspace.Vehicles:GetChildren() do
		local p = m:FindFirstChild(name, true)
		local d = p and root and (p.Parent.Position - root.Position).Magnitude
		if d and d < bd then best, bd = p, d end
	end
	return best
end
go.OnClientInvoke = function(code)
	local word, rest = code:match("^(%S+)%s*(.*)$")
	if word == "leave" then task.delay(0.2, function() game:GetService("StudioTestService"):LeaveTest() end) return "bye" end
	if word == "sees" then local p = prompt(rest) return tostring(p ~= nil and p.Enabled and p.MaxActivationDistance > 0) end
	if word == "hold" then
		local p = prompt(rest) if not p then return "no prompt" end
		local d = p.MaxActivationDistance
		p:InputHoldBegin() task.wait(p.HoldDuration + 0.3) p:InputHoldEnd()
		return "held, reach " .. d .. " enabled " .. tostring(p.Enabled)
	end
	if word == "shown" then local o = me.PlayerGui:FindFirstChild(rest, true) while o and o:IsA("GuiObject") do if not o.Visible then return "false" end o = o.Parent end return tostring(o ~= nil) end
	if word == "bodies" then local n = 0 for _, c in workspace:GetChildren() do if c.Name == "Limp" then n += 1 end end return tostring(n) end
	if word == "frames" then local n = 0 local c = game:GetService("RunService").RenderStepped:Connect(function() n += 1 end) task.wait(1) c:Disconnect() return tostring(n) end
	if word == "text" then
		for _, d in me.PlayerGui:GetDescendants() do if d:IsA("TextLabel") and d.Text:find(rest, 1, true) and d.Text ~= "MPH" then return d.Text end end
		return "nothing"
	end
	if word == "errors" then
		local n, o = {}, {}
		for _, e in game:GetService("LogService"):GetLogHistory() do if e.messageType == Enum.MessageType.MessageError and not e.message:find("EditableMesh") then local k = e.message:sub(1, 170) n[k] = (n[k] or 0) + 1 end end
		for k, v in n do table.insert(o, v .. "x " .. k) end
		return #o == 0 and "none" or table.concat(o, " || ")
	end
	return RS:WaitForChild("BotCtl", 5) and RS.BotCtl:Invoke(code)
end
