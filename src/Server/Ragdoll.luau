--!strict
local Ragdoll = {}

type Session = {
	humanoid: Humanoid,
	requiresNeck: boolean,
	platformStand: boolean,
	autoRotate: boolean,
	joints: { Motor6D | AnimationConstraint },
	created: { Instance },
	timer: thread?,
}

local sessions: { [Model]: Session } = {}

-- Restore only the properties and joints owned by this ragdoll session.
function Ragdoll.Restore(character: Model)
	local session = sessions[character]
	if not session then
		return
	end
	sessions[character] = nil
	if session.timer then
		task.cancel(session.timer)
	end
	for _, joint in session.joints do
		if joint.Parent then
			joint.Enabled = true
		end
	end
	for _, instance in session.created do
		instance:Destroy()
	end
	local humanoid = session.humanoid
	if humanoid.Parent then
		humanoid.RequiresNeck = session.requiresNeck
		humanoid.PlatformStand = session.platformStand
		humanoid.AutoRotate = session.autoRotate
	end
end

-- Supports R6/legacy Motor6Ds and upgraded R15 joints with existing sockets.
function Ragdoll.Apply(character: Model, duration: number): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not (duration > 0 and duration < math.huge) then
		return false
	end
	local session = sessions[character]
	if session then
		if session.timer then
			task.cancel(session.timer)
		end
	else
		local created: Session = {
			humanoid = humanoid,
			requiresNeck = humanoid.RequiresNeck,
			platformStand = humanoid.PlatformStand,
			autoRotate = humanoid.AutoRotate,
			joints = {},
			created = {},
			timer = nil,
		}
		session = created
		humanoid.RequiresNeck = false
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
		local sockets: { [Attachment]: { [Attachment]: boolean } } = {}
		local descendants = character:GetDescendants()
		for _, child in descendants do
			if child:IsA("BallSocketConstraint") and child.Enabled then
				local first, second = child.Attachment0, child.Attachment1
				if first and second then
					sockets[first] = sockets[first] or {}
					sockets[second] = sockets[second] or {}
					sockets[first][second] = true
					sockets[second][first] = true
				end
			end
		end
		for _, joint in descendants do
			if joint:IsA("AnimationConstraint") and joint.Enabled then
				local first, second = joint.Attachment0, joint.Attachment1
				if first and second and sockets[first] and sockets[first][second] then
					joint.Enabled = false
					table.insert(session.joints, joint)
				end
			elseif joint:IsA("Motor6D") and joint.Enabled then
				local first, second = joint.Part0, joint.Part1
				if not first or not second or first.Name == "HumanoidRootPart" then
					continue
				end
				local a = Instance.new("Attachment")
				a.CFrame = joint.C0
				a.Parent = first
				local b = Instance.new("Attachment")
				b.CFrame = joint.C1
				b.Parent = second
				local socket = Instance.new("BallSocketConstraint")
				socket.Attachment0 = a
				socket.Attachment1 = b
				socket.LimitsEnabled = true
				socket.UpperAngle = 65
				socket.Parent = second
				table.insert(session.created, socket)
				table.insert(session.created, a)
				table.insert(session.created, b)
				joint.Enabled = false
				table.insert(session.joints, joint)
			end
		end
		sessions[character] = session
	end
	local current = session
	current.timer = task.delay(duration, function()
		current.timer = nil
		Ragdoll.Restore(character)
	end)
	return true
end

return Ragdoll
