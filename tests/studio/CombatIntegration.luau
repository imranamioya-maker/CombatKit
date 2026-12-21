--!strict
local ServerScriptService = game:GetService("ServerScriptService")

local Arena = require(ServerScriptService.Demo.Arena)
local Combat = require(ServerScriptService.CombatKitServer.Combat)

return function()
	local scene = Instance.new("Folder")
	scene.Name = "CombatKitIntegrationFixtures"
	scene.Parent = workspace

	local remote = Instance.new("RemoteEvent")
	remote.Parent = scene
	local service = Combat.new({ world = workspace, remote = remote })
	local ok, failure = xpcall(function()
		local origin = Vector3.new(0, 200, 200)
		local attacker = Arena.CreateFighter(scene, origin, true)
		local target, targetHealth = Arena.CreateFighter(scene, origin + Vector3.new(0, 0, -4), true)
		target:PivotTo(CFrame.lookAt(origin + Vector3.new(0, 0, -4), origin))

		assert(not service:Request(attacker, "Attack"), "Unregistered fighter attacked")
		service:Register(attacker)
		service:Register(target)
		assert(not service:Request(attacker, "UnknownAction"), "Unknown action was accepted")

		local function waitFor(seconds: number, predicate: () -> boolean)
			local deadline = os.clock() + seconds
			repeat
				if predicate() then
					return true
				end
				task.wait()
			until os.clock() >= deadline
			return predicate()
		end

		local fullHealth = targetHealth.Health
		assert(service:Request(attacker, "Attack"))
		assert(not service:Request(attacker, "Attack"), "Recovery allowed a second attack")
		assert(waitFor(2, function()
			return targetHealth.Health < fullHealth
		end), "Attack did not damage a target in front")
		assert(math.abs(targetHealth.Health - (fullHealth - 10)) < 0.01, "Unexpected first-hit damage")

		service:Unregister(attacker)
		service:Register(attacker)
		target:PivotTo(CFrame.new(origin + Vector3.new(0, 0, -40)))
		local previous = targetHealth.Health
		assert(service:Request(attacker, "Attack"))
		task.wait(0.34)
		assert(targetHealth.Health == previous, "Melee damage crossed forty studs")

		service:Unregister(attacker)
		service:Register(attacker)
		target:PivotTo(CFrame.lookAt(origin + Vector3.new(0, 0, -4), origin))
		assert(service:Request(target, "BlockStart"))
		task.wait(0.35)
		assert(service:Request(attacker, "Attack"))
		assert(waitFor(2, function()
			return targetHealth.Health < previous
		end), "Guard chip damage did not resolve")
		assert(math.abs(targetHealth.Health - (previous - 2)) < 0.01, "Guard did not reduce damage")
		assert(service:Request(target, "BlockEnd"))

		service:Unregister(attacker)
		service:Register(attacker)
		local blocker = Instance.new("Part")
		blocker.Name = "LineOfSightWall"
		blocker.Anchored = true
		blocker.Size = Vector3.new(6, 6, 0.5)
		blocker.Position = origin + Vector3.new(0, 0, -2)
		blocker.Parent = scene
		local guardedHealth = targetHealth.Health
		assert(service:Request(attacker, "Attack"))
		task.wait(0.34)
		assert(targetHealth.Health == guardedHealth, "Attack passed through a wall")
	end, debug.traceback)
	service:Destroy()
	scene:Destroy()
	assert(ok, failure)
	return "CombatKit integration passed: registration, action allowlist, recovery, melee overlap, range, block and wall occlusion"
end

