--!strict
local NPC = {}

export type Options = {
	range: number?,
	attackRange: number?,
	interval: number?,
	canAct: ((Model) -> boolean)?,
}

local function getRoot(character: Model): BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- Simple, bounded-rate pursuit for open arenas. Integrate a custom navigator for complex maps.
function NPC.Start(
	character: Model,
	getTargets: () -> { Model },
	attack: (Model) -> (),
	options: Options?
): () -> ()
	local config: Options = options or {}
	local range = config.range or 45
	local reach = config.attackRange or 4.5
	local interval = config.interval or 0.2
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	assert(humanoid and getRoot(character), "NPC needs a living Humanoid and HumanoidRootPart")
	assert(range > 0 and reach > 0 and interval >= 0.05, "Invalid NPC options")
	local canAct: (Model) -> boolean = config.canAct or function()
		return true
	end
	local running = true
	task.spawn(function()
		while running and character:IsDescendantOf(workspace) do
			local root = getRoot(character)
			if not root then
				break
			end
			local position = root.Position
			local nearest: BasePart? = nil
			local best = range
			if canAct(character) then
				for _, target in getTargets() do
					if target == character or not target:IsDescendantOf(workspace) then
						continue
					end
					local targetRoot = getRoot(target)
					if targetRoot then
						local distance = (targetRoot.Position - position).Magnitude
						if distance < best then
							nearest, best = targetRoot, distance
						end
					end
				end
			end
			if nearest and best > reach then
				humanoid:MoveTo(nearest.Position)
			else
				humanoid:MoveTo(position)
				if nearest then
					local goal = Vector3.new(nearest.Position.X, position.Y, nearest.Position.Z)
					if (goal - position).Magnitude > 0.01 then
						root.CFrame = CFrame.lookAt(position, goal)
					end
					attack(character)
				end
			end
			task.wait(interval)
		end
	end)
	return function()
		running = false
		local root = getRoot(character)
		if root then
			humanoid:MoveTo(root.Position)
		end
	end
end

return NPC
