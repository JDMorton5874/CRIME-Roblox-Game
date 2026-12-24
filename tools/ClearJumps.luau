--[[
	ClearJumps: takes away trees that stand on a stunt ramp or in its run-up, leaves and trunk together.
	Run it once in Edit after planting trees or moving a ramp.
]]
return function(): string
	local J = require(game.ReplicatedStorage.Shared.StuntJumps:Clone())
	local map, gone = workspace.Map, {}
	for _, j in J.list do
		for _, trunk in workspace:GetPartBoundsInBox(j.base * CFrame.new(0, 5, 40), Vector3.new(24, 9, 180)) do
			if trunk.Name == "Trunk" and trunk.Parent then
				local p = trunk.Position
				for _, folder in { map.Trees, map.PalmStrip } do
					for _, t in folder:GetDescendants() do
						if t:IsA("BasePart") and Vector2.new(t.Position.X - p.X, t.Position.Z - p.Z).Magnitude < 3 then
							t:Destroy()
						end
					end
				end
				trunk:Destroy()
				table.insert(gone, j.id)
			end
		end
	end
	return #gone .. " trees gone: " .. table.concat(gone, " ")
end
