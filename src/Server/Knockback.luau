--!strict
local Knockback = {}

-- Applies a mass-independent change in velocity to the character assembly.
function Knockback.Apply(character: Model, velocity: Vector3): boolean
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not root
		or not root:IsA("BasePart")
		or not root:IsDescendantOf(workspace)
		or root.Anchored
		or not (velocity.Magnitude < math.huge)
	then
		return false
	end
	local mass = root.AssemblyMass
	if not (mass > 0 and mass < math.huge) then
		return false
	end
	root:ApplyImpulse(velocity * mass)
	return true
end

return Knockback
