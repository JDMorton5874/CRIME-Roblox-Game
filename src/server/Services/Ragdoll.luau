--[[
	Ragdoll: a body goes limp for the few seconds until somebody is back on their feet. Its joints turn into ball joints
	that only bend as far as people do. No blood, nothing comes off, and nobody stays lying around.
]]
local V3 = Vector3.new
local Ragdoll = {}

-- how far a joint bends in degrees: to the sides, then backwards and forwards
local bends = {
	Neck = { 22, -35, 35 }, Waist = { 14, -22, 30 }, Shoulder = { 62, -50, 165 }, Elbow = { 8, 0, 130 }, Wrist = { 14, -30, 30 },
	Hip = { 28, -30, 95 }, Knee = { 7, -125, 0 }, Ankle = { 12, -25, 25 },
}
local function bendOf(name: string): { number }
	for part, b in bends do
		if name:find(part) then
			return b
		end
	end
	return { 40, -45, 45 }
end

-- Keeps a character in one piece when it goes down
function Ragdoll.ready(hum: Humanoid)
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false
end

-- push: the speed the body is thrown with
function Ragdoll.on(char: Model, push: Vector3?)
	if char:GetAttribute("Limp") then
		return
	end
	char:SetAttribute("Limp", true)
	local root = char.PrimaryPart
	for _, j in char:GetDescendants() do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 and j.Part0 ~= root then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.CFrame, b.CFrame = j.C0, j.C1
			a.Parent, b.Parent = j.Part0, j.Part1
			local limit = bendOf(j.Name)
			local s = Instance.new("BallSocketConstraint")
			s.Attachment0, s.Attachment1 = a, b
			s.LimitsEnabled, s.TwistLimitsEnabled = true, true
			s.UpperAngle, s.TwistLowerAngle, s.TwistUpperAngle = limit[1], limit[2], limit[3]
			s.MaxFrictionTorque = 60
			s.Parent = j.Part0
			local n = Instance.new("NoCollisionConstraint")
			n.Part0, n.Part1 = j.Part0, j.Part1
			n.Parent = j.Part0
			j.Enabled = false
		elseif j:IsA("AnimationConstraint") then
			j.Enabled = false -- newer bodies have their ball joints built in
		end
	end
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = p ~= root and p.Parent == char
			p.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.7, 0.05)
			if p:CanSetNetworkOwnership() then
				p:SetNetworkOwner(nil)
			end
			if push then
				p.AssemblyLinearVelocity = push
				p.AssemblyAngularVelocity = V3(math.random(-6, 6), math.random(-4, 4), math.random(-6, 6))
			end
		end
	end
end

return Ragdoll
