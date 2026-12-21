--!strict
local Hitbox = {}

function Hitbox.Resolve(part: Instance): Model?
	local ancestor: Instance? = part
	while ancestor do
		if ancestor:IsA("Model") then
			local humanoid = ancestor:FindFirstChildOfClass("Humanoid")
			if humanoid then
				return if humanoid.Health > 0 then ancestor else nil
			end
		end
		ancestor = ancestor.Parent
	end
	return nil
end

-- Broad phase by bounding box, followed by one visibility check per character.
function Hitbox.Box(world: WorldRoot, attacker: Model, frame: CFrame, size: Vector3): { Model }
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { attacker }
	local visibility = RaycastParams.new()
	visibility.FilterDescendantsInstances = { attacker }
	visibility.IgnoreWater = true
	local origin = attacker:GetPivot().Position
	local candidates: { Model } = {}
	local distances: { [Model]: number } = {}
	local seen: { [Model]: boolean } = {}
	for _, part in world:GetPartBoundsInBox(frame, size, overlap) do
		local target = Hitbox.Resolve(part)
		if not target or seen[target] then
			continue
		end
		seen[target] = true
		local root = target:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			continue
		end
		local delta = root.Position - origin
		local obstruction = world:Raycast(origin, delta, visibility)
		if not obstruction or obstruction.Instance:IsDescendantOf(target) then
			distances[target] = delta.Magnitude
			table.insert(candidates, target)
		end
	end
	table.sort(candidates, function(left, right)
		return distances[left] < distances[right]
	end)
	return candidates
end

return Hitbox
