--!strict
-- Server-side integration suite. Run during a Studio Play session on the server:
--   return require(game.ServerStorage.CombatIntegration)()
local ServerScriptService = game:GetService("ServerScriptService")

local Arena = require(ServerScriptService.Demo.Arena)
local Combat = require(ServerScriptService.CombatKitServer.Combat)
local Config = require(ServerScriptService.CombatKitServer.Config)

type Context = {
	scene: Folder,
	origin: Vector3,
	service: (options: { [string]: any }?) -> Combat.Service,
	pair: (service: Combat.Service, gap: number?) -> (Model, Model, Humanoid),
}

local function waitFor(seconds: number, predicate: () -> boolean): boolean
	local deadline = os.clock() + seconds
	repeat
		if predicate() then
			return true
		end
		task.wait()
	until os.clock() >= deadline
	return predicate()
end

local function near(actual: number, expected: number, label: string)
	assert(
		math.abs(actual - expected) < 0.01,
		string.format("%s: expected %g, got %g", label, expected, actual)
	)
end

local cases: { { name: string, run: (Context) -> () } } = {}
local function case(name: string, run: (Context) -> ())
	table.insert(cases, { name = name, run = run })
end

case("registration and liveness", function(ctx)
	local service = ctx.service()
	local loose = Instance.new("Model")
	loose.Parent = ctx.scene
	assert(not service:Register(loose), "Registered a model without a Humanoid")
	local attacker = Arena.CreateFighter(ctx.scene, ctx.origin, true)
	local corpse, corpseHumanoid = Arena.CreateFighter(ctx.scene, ctx.origin + Vector3.new(8, 0, 0), true)
	assert(not service:Request(attacker, "Attack"), "Unregistered fighter attacked")
	assert(service:Register(attacker), "Register failed")
	assert(service:Register(attacker), "Register is not idempotent")
	corpseHumanoid.Health = 0
	assert(not service:Register(corpse), "Registered a dead fighter")
	local ok, reason = service:Request(attacker, "Nope")
	assert(not ok and reason == "UnknownAction", "Unknown action was accepted: " .. tostring(reason))
	service:Unregister(attacker)
	ok, reason = service:Request(attacker, "Attack")
	assert(not ok and reason == "Unavailable", "Unregistered fighter was not rejected")
end)

case("melee damage, recovery and range", function(ctx)
	local service = ctx.service()
	local attacker, target, health = ctx.pair(service)
	local full = health.Health
	assert(service:Request(attacker, "Attack"))
	local ok, reason = service:Request(attacker, "Attack")
	assert(not ok and reason == "Busy", "Recovery allowed a second attack")
	assert(
		waitFor(1, function()
			return health.Health < full
		end),
		"Attack did not damage a target in front"
	)
	near(health.Health, full - 10, "first combo hit")
	task.wait(0.3)
	target:PivotTo(CFrame.new(ctx.origin + Vector3.new(0, 0, -40)))
	local previous = health.Health
	assert(service:Request(attacker, "Attack"))
	task.wait(0.4)
	assert(health.Health == previous, "Melee damage crossed forty studs")
end)

case("combo sequence 10/14/22 and reset", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service)
	local expected = { 10, 14, 22, 10 }
	for index, damage in expected do
		if index == 4 then
			task.wait(1.3) -- longer than the 1.15 s combo window
		end
		local before = health.Health
		assert(
			waitFor(1, function()
				return (service:Request(attacker, "Attack"))
			end),
			"Combo step was never accepted"
		)
		assert(
			waitFor(1, function()
				return health.Health < before
			end),
			"Combo step did not land"
		)
		near(before - health.Health, damage, "combo step " .. index)
	end
end)

case("guard chip and facing", function(ctx)
	local service = ctx.service()
	local attacker, target, health = ctx.pair(service)
	assert(service:Request(target, "BlockStart"))
	local ok, reason = service:Request(target, "BlockStart")
	assert(not ok, "Second BlockStart accepted: " .. tostring(reason))
	task.wait(0.4) -- leave the parry window
	local before = health.Health
	assert(service:Request(attacker, "Attack"))
	assert(
		waitFor(1, function()
			return health.Health < before
		end),
		"Guard chip did not resolve"
	)
	near(before - health.Health, 2, "20% chip damage")
	ok, reason = service:Request(target, "Attack")
	assert(not ok and reason == "Blocking", "Attacked while guarding: " .. tostring(reason))

	-- Guard only protects the front arc.
	task.wait(0.4)
	target:PivotTo(
		CFrame.lookAt(target:GetPivot().Position, target:GetPivot().Position + Vector3.new(0, 0, -1))
	)
	before = health.Health
	assert(service:Request(attacker, "Attack"))
	assert(
		waitFor(1, function()
			return health.Health < before
		end),
		"Rear attack did not land"
	)
	near(before - health.Health, 14, "rear attack ignores guard")
	assert(service:Request(target, "BlockEnd"))
end)

case("parry window stuns the attacker", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service)
	local target = health.Parent :: Model
	local before = health.Health
	assert(service:Request(target, "BlockStart"))
	assert(service:Request(attacker, "Attack")) -- 0.12 s windup lands inside the 0.16 s window
	task.wait(0.45)
	assert(health.Health == before, "Parried attack dealt damage")
	local ok, reason = service:Request(attacker, "Attack")
	assert(not ok and reason == "Busy", "Parry did not stun the attacker")
	task.wait(0.6)
	assert(service:Request(attacker, "Attack"), "Attacker stayed stunned past 0.55 s")
end)

case("dodge window and recovery", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service)
	local target = health.Parent :: Model
	local before = health.Health
	assert(service:Request(target, "Dodge"))
	assert(service:Request(attacker, "Attack"))
	task.wait(0.4)
	assert(health.Health == before, "Dodged attack dealt damage")
	local ok, reason = service:Request(target, "Dodge")
	assert(not ok and reason == "Busy", "Dodge recovery was not enforced")
	task.wait(0.5)
	assert(service:Request(attacker, "Attack"), "Attacker was stunned by a dodge")
	assert(
		waitFor(1, function()
			return health.Health < before
		end),
		"Attack after the dodge window missed"
	)
end)

case("Bolt projectile damage and cooldown", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service, 20)
	local before = health.Health
	assert(service:Request(attacker, "Bolt"))
	local cooldown = service:GetCooldown(attacker, "Bolt")
	assert(cooldown > 2.9 and cooldown <= 3, "Unexpected cooldown " .. cooldown)
	assert(
		waitFor(2, function()
			return health.Health < before
		end),
		"Bolt did not hit a target twenty studs away"
	)
	near(before - health.Health, 25, "Bolt damage")
	task.wait(0.2) -- past the 0.55 s windup + recovery, still inside the 3 s cooldown
	local ok, reason = service:Request(attacker, "Bolt")
	assert(not ok and reason == "Cooldown", "Bolt cooldown was not enforced: " .. tostring(reason))
	assert(service:GetCooldown(attacker, "Unknown") == 0, "Unknown cooldown is not zero")
end)

case("Bolt stops at walls", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service, 20)
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(10, 10, 1)
	wall.Position = ctx.origin + Vector3.new(0, 0, -10)
	wall.Parent = ctx.scene
	local before = health.Health
	assert(service:Request(attacker, "Bolt"))
	task.wait(1)
	assert(health.Health == before, "Bolt passed through a wall")
end)

case("melee respects walls", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service)
	local wall = Instance.new("Part")
	wall.Anchored = true
	wall.Size = Vector3.new(6, 6, 0.5)
	wall.Position = ctx.origin + Vector3.new(0, 0, -2)
	wall.Parent = ctx.scene
	local before = health.Health
	assert(service:Request(attacker, "Attack"))
	task.wait(0.4)
	assert(health.Health == before, "Attack passed through a wall")
end)

case("stun cancels windup and blocks actions", function(ctx)
	local service = ctx.service()
	local attacker, _, health = ctx.pair(service)
	local before = health.Health
	assert(not service:Stun(attacker, 0), "Zero stun accepted")
	assert(not service:Stun(attacker, 0 / 0), "NaN stun accepted")
	assert(not service:Stun(attacker, 16), "Stun above 15 s accepted")
	assert(service:Request(attacker, "Attack"))
	assert(service:Stun(attacker, 0.5))
	task.wait(0.3)
	assert(health.Health == before, "Stun did not cancel the pending attack")
	local ok, reason = service:Request(attacker, "Dodge")
	assert(not ok and reason == "Busy", "Stunned fighter acted")
	task.wait(0.4)
	assert(service:Request(attacker, "Dodge"), "Stun did not expire")
end)

case("statuses are bounded timed flags", function(ctx)
	local service = ctx.service()
	local attacker = ctx.pair(service)
	assert(not service:ApplyStatus(attacker, "", 1), "Empty status name accepted")
	assert(not service:ApplyStatus(attacker, string.rep("x", 41), 1), "Long status name accepted")
	assert(not service:ApplyStatus(attacker, "Burn", 0 / 0), "NaN status duration accepted")
	assert(service:ApplyStatus(attacker, "Burn", 0.3))
	assert(
		service:HasStatus(attacker, "Burn") and not service:HasStatus(attacker, "Frozen"),
		"HasStatus mismatch"
	)
	assert(service:ApplyStatus(attacker, "Burn", 0.05), "Refresh rejected")
	task.wait(0.15)
	assert(service:HasStatus(attacker, "Burn"), "Shorter refresh shortened an existing status")
	task.wait(0.25)
	assert(not service:HasStatus(attacker, "Burn"), "Status did not expire")
	for index = 1, 32 do
		assert(service:ApplyStatus(attacker, "S" .. index, 5))
	end
	assert(not service:ApplyStatus(attacker, "S33", 5), "Status cap of 32 not enforced")
	assert(service:ApplyStatus(attacker, "S1", 6), "Refreshing an existing status hit the cap")
end)

case("authorize policy fails closed", function(ctx)
	local function expectNoDamage(label: string, authorize: (Model, Model) -> boolean)
		local service = ctx.service({ authorize = authorize })
		local attacker, target, health = ctx.pair(service)
		local before = health.Health
		assert(service:Request(attacker, "Attack"))
		task.wait(0.4)
		assert(health.Health == before, label .. " policy still allowed damage")
		service:Destroy()
		attacker:Destroy()
		target:Destroy()
	end
	expectNoDamage("denying", function()
		return false
	end)
	expectNoDamage("erroring", function(): boolean
		error("policy failure")
	end)
	expectNoDamage("yielding", function(): boolean
		task.wait()
		return true
	end)
	expectNoDamage("truthy non-boolean", function(): boolean
		return (1 :: any) :: boolean
	end)
end)

case("lifecycle: target removal, attacker removal, Destroy", function(ctx)
	local service = ctx.service()
	local attacker, target = ctx.pair(service)
	assert(service:Request(attacker, "Attack"))
	target:Destroy()
	task.wait(0.3) -- resolving against a removed target must not error

	local second, _, secondHealth = ctx.pair(service)
	local before = secondHealth.Health
	assert(service:Request(second, "Attack"))
	second:Destroy()
	task.wait(0.3)
	assert(secondHealth.Health == before, "Removed attacker's pending attack resolved")

	local third = ctx.pair(service)
	local remote = (service :: any)._remote :: RemoteEvent
	local reused = pcall(function()
		return Combat.new({ world = workspace, remote = remote })
	end)
	assert(not reused, "A RemoteEvent was bound twice")
	service:Destroy()
	service:Destroy()
	local ok, reason = service:Request(third, "Attack")
	assert(not ok and reason == "Unavailable", "Destroyed service accepted a request")
	assert(not service:Register(third), "Destroyed service registered a fighter")
	local rebound = Combat.new({ world = workspace, remote = remote })
	rebound:Destroy()
end)

case("configuration validation", function(ctx)
	local remote = Instance.new("RemoteEvent")
	remote.Parent = ctx.scene
	local base: Config.Attack = {
		damage = 5,
		windup = 0.1,
		recovery = 0.2,
		size = Vector3.new(4, 4, 4),
		offset = CFrame.new(0, 0, -2),
	}
	local function rejects(label: string, options: { [string]: any })
		options.world = workspace
		options.remote = remote
		assert(not pcall(Combat.new, options :: any), label .. " was accepted")
	end
	local nan: Config.Attack = {
		damage = 0 / 0,
		windup = base.windup,
		recovery = base.recovery,
		size = base.size,
		offset = base.offset,
	}
	rejects("NaN damage", { combo = { nan } })
	rejects("empty combo", { combo = {} })
	rejects("reserved ability name", { abilities = { Attack = { attack = base, cooldown = 1 } } })
	rejects("invalid ability name", { abilities = { ["bad name"] = { attack = base, cooldown = 1 } } })
	rejects("zero cooldown", { abilities = { Zap = { attack = base, cooldown = 0 } } })
	rejects(
		"fast projectile",
		{ abilities = { Zap = { attack = base, cooldown = 1, projectileSpeed = 900 } } }
	)
	local service = Combat.new({ world = workspace, remote = remote, combo = { base } })
	service:Destroy()
end)

case("knockback moves an unanchored fighter", function(ctx)
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(80, 1, 80)
	floor.Position = ctx.origin - Vector3.new(0, 3.6, 10)
	floor.Parent = ctx.scene
	local shove: Config.Attack = {
		damage = 1,
		windup = 0.05,
		recovery = 0.2,
		size = Vector3.new(5, 5, 6),
		offset = CFrame.new(0, 0, -3),
		knockback = 60,
	}
	local service = ctx.service({ combo = { shove } })
	local attacker = Arena.CreateFighter(ctx.scene, ctx.origin, true)
	local target, health = Arena.CreateFighter(ctx.scene, ctx.origin + Vector3.new(0, 0, -4), false)
	health.WalkSpeed = 0
	target:PivotTo(CFrame.lookAt(ctx.origin + Vector3.new(0, 0, -4), ctx.origin))
	assert(service:Register(attacker) and service:Register(target), "Fixture registration failed")
	task.wait(0.5) -- settle on the floor
	local start = target:GetPivot().Position
	assert(service:Request(attacker, "Attack"))
	task.wait(0.6)
	local moved = target:GetPivot().Position - start
	assert(moved.Z < -2, string.format("Knockback moved the target only %.2f studs away", -moved.Z))
end)

return function(): string
	local results = {}
	local failures = 0
	for index, spec in cases do
		local scene = Instance.new("Folder")
		scene.Name = "CombatKitIntegrationFixtures"
		scene.Parent = workspace
		local services: { Combat.Service } = {}
		local origin = Vector3.new(index * 30, 200, 200)
		local ctx: Context = {
			scene = scene,
			origin = origin,
			service = function(options)
				local remote = Instance.new("RemoteEvent")
				remote.Parent = scene
				local merged: { [string]: any } = table.clone(options or {})
				merged.world = workspace
				merged.remote = remote
				local service = Combat.new(merged :: any)
				table.insert(services, service)
				return service
			end,
			pair = function(service, gap)
				local distance = gap or 4
				local attacker = Arena.CreateFighter(scene, origin, true)
				local target, health = Arena.CreateFighter(scene, origin + Vector3.new(0, 0, -distance), true)
				target:PivotTo(CFrame.lookAt(origin + Vector3.new(0, 0, -distance), origin))
				assert(service:Register(attacker) and service:Register(target), "Fixture registration failed")
				return attacker, target, health
			end,
		}
		local ok, failure = (xpcall :: any)(spec.run, debug.traceback, ctx)
		for _, service in services do
			service:Destroy()
		end
		scene:Destroy()
		if ok then
			table.insert(results, "PASS " .. spec.name)
		else
			failures += 1
			table.insert(results, "FAIL " .. spec.name .. "\n" .. tostring(failure))
		end
	end
	local summary =
		string.format("%d/%d cases passed\n%s", #cases - failures, #cases, table.concat(results, "\n"))
	assert(failures == 0, summary)
	return summary
end
