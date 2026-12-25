--[[
	Loader: brings changed scripts from one uploaded model into Studio. Run it once in Edit, then use
		_G.pull(assetId, "some text that is new in this upload")   takes the scripts over
		_G.clean()                                                 takes the test tools out before saving
		_G.arm(assetId)                                            and puts them back from the last upload
		_G.runMulti()                                              three players on one server, result in _G.multi
	Every script in the upload knows a checksum of what Studio should hold right now. If somebody changed it in Studio in
	the meantime, nothing is overwritten.
]]
local SS, SSS, RS = game:GetService("ServerStorage"), game:GetService("ServerScriptService"), game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer").StarterPlayerScripts

local function norm(s: string): string
	return (s:gsub("\r\n", "\n"):gsub("\n+$", "")) .. "\n"
end
local function sumof(s: string): string
	local h = 5381
	for i = 1, #s do
		h = (h * 33 + s:byte(i)) % 4294967296
	end
	return #s .. ":" .. string.format("%.0f", h)
end

-- where a file of the repository lives in the game: folder, name, class
local function place(rel: string): (Instance?, string, string)
	local name = rel:match("([^/]+)%.luau$"):gsub("%.server$", ""):gsub("%.client$", "")
	if rel:find("^src/shared/") then
		return RS.Shared, name, "ModuleScript"
	elseif rel:find("^src/server/Services/") then
		return SSS.Services, name, "ModuleScript"
	elseif rel:find("^src/server/") then
		return SSS, name, "Script"
	elseif rel:find("^src/client/Modules/") then
		return SP.Client.Modules, name, "ModuleScript"
	elseif rel:find("^src/client/") then
		return SP, name, "LocalScript"
	elseif rel:find("^tools/") then
		return SS.BuildTools, name, "ModuleScript"
	end
	return nil, name, ""
end

function _G.pull(id: number, new: string?): string
	for try = 1, 14 do
		local ok, box = pcall(function()
			return game:GetService("InsertService"):LoadAsset(id)
		end)
		if ok and box then
			local push = box:FindFirstChild("Push", true)
			local tests = box:FindFirstChild("_Tests", true)
			local fresh = new == nil
			for _, d in box:GetDescendants() do
				if not fresh and d:IsA("LuaSourceContainer") and d.Source:find(new :: string, 1, true) then
					fresh = true
				end
			end
			if fresh and push then
				local todo, bad, names = {}, {}, {}
				for _, m in push:GetChildren() do
					local base = m:FindFirstChild("Base")
					if base then
						local parent, name, class = place(m.Name)
						local have = parent and parent:FindFirstChild(name)
						if not parent then
							table.insert(bad, m.Name .. " has no home")
						elseif base.Value == "new" and have and norm(have.Source) ~= norm(m.Source) or base.Value ~= "new" and (not have or sumof(norm(have.Source)) ~= base.Value) then
							table.insert(bad, name .. " is different in Studio")
						else
							table.insert(todo, { parent = parent, name = name, class = class, source = norm(m.Source), have = have })
						end
					end
				end
				if #bad > 0 then
					box:Destroy()
					return "FAILED: " .. table.concat(bad, ", ")
				end
				for _, t in todo do
					local s = t.have
					if not s then
						s = Instance.new(t.class)
						s.Name = t.name
						s.Parent = t.parent
					end
					s.Source = t.source
					table.insert(names, t.name)
				end
				if tests then
					if SS:FindFirstChild("_Tests") then
						SS._Tests:Destroy()
					end
					tests.Parent = SS
				end
				box:Destroy()
				return "try " .. try .. ": " .. table.concat(names, ", ") .. " + tests armed"
			end
			box:Destroy()
		end
		task.wait(5)
	end
	return "FAILED: still the old upload"
end

function _G.arm(id: number): string
	local box = game:GetService("InsertService"):LoadAsset(id)
	local tests = box:FindFirstChild("_Tests", true)
	if tests then
		if SS:FindFirstChild("_Tests") then
			SS._Tests:Destroy()
		end
		tests.Parent = SS
	end
	box:Destroy()
	return tests and "tests armed" or "FAILED: no tests in this upload"
end

function _G.clean(): string
	for _, n in { "_Tests", "Push" } do
		if SS:FindFirstChild(n) then
			SS[n]:Destroy()
		end
	end
	if SSS:FindFirstChild("Multi") then
		SSS.Multi:Destroy()
	end
	local t = {}
	for _, c in SS:GetChildren() do
		table.insert(t, c.Name)
	end
	table.sort(t)
	return table.concat(t, ",")
end

-- "multi" runs the whole test and closes everything again, "hand" only sets the scene and waits (see Multi)
function _G.runMulti(kind: string?)
	_G.multi = nil
	if SSS:FindFirstChild("Multi") then
		SSS.Multi:Destroy()
	end
	local m = SS._Tests.Multi:Clone()
	m.Enabled = true
	m.Parent = SSS
	task.spawn(function()
		local ok, r = pcall(function()
			return game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(3, kind or "multi")
		end)
		_G.multi = tostring(ok) .. "\n" .. tostring(r)
		if SSS:FindFirstChild("Multi") then
			SSS.Multi:Destroy()
		end
	end)
end

return "loader ready"
