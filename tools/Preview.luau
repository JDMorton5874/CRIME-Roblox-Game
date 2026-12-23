-- Lines up preview cars on the stage. Edit mode only.
return function(ids, spacing, yaw)
	local Specs = require(script.Parent.CarSpecs)
	local stage = workspace:FindFirstChild("_Stage")
	local old = stage:FindFirstChild("Cars")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Cars"
	folder.Parent = stage
	local out = {}
	for i, id in ids do
		local ok, res = pcall(function()
			local cf = CFrame.new((i - 1) * (spacing or 13), 500, 3000) * CFrame.Angles(0, math.rad(yaw or 0), 0)
			local m = Specs.make(id, cf, false)
			m.Parent = folder
			return m:GetAttribute("Tris")
		end)
		table.insert(out, id .. " " .. tostring(res))
		task.wait()
	end
	return table.concat(out, " | ")
end
