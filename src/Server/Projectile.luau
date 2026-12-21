--!strict
local Projectile = {}

type Active = {
	position: Vector3,
	velocity: Vector3,
	remaining: number,
	filter: RaycastParams,
	impact: (RaycastResult) -> (),
}

export type Simulator = {
	_world: WorldRoot,
	_limit: number,
	_active: { Active },
	Launch: (
		self: Simulator,
		owner: Model,
		origin: Vector3,
		velocity: Vector3,
		lifetime: number,
		onImpact: (RaycastResult) -> ()
	) -> boolean,
	Step: (self: Simulator, dt: number) -> (),
	Clear: (self: Simulator) -> (),
}

function Projectile.Launch(
	self: Simulator,
	owner: Model,
	origin: Vector3,
	velocity: Vector3,
	lifetime: number,
	onImpact: (RaycastResult) -> ()
): boolean
	local speed = velocity.Magnitude
	if
		#self._active >= self._limit
		or not (speed > 0 and speed <= 15000)
		or not (origin.Magnitude < math.huge)
		or not (lifetime > 0 and lifetime < math.huge)
	then
		return false
	end
	local filter = RaycastParams.new()
	filter.FilterDescendantsInstances = { owner }
	filter.IgnoreWater = true
	table.insert(self._active, {
		position = origin,
		velocity = velocity,
		remaining = lifetime,
		filter = filter,
		impact = onImpact,
	})
	return true
end

function Projectile.Step(self: Simulator, dt: number)
	if not (dt > 0 and dt < math.huge) then
		return
	end
	local impacts: { { callback: (RaycastResult) -> (), result: RaycastResult } } = {}
	local active = self._active
	for index = #active, 1, -1 do
		local shot = active[index]
		local elapsed = math.min(dt, shot.remaining, 15000 / shot.velocity.Magnitude)
		local offset = shot.velocity * elapsed
		local hit = self._world:Raycast(shot.position, offset, shot.filter)
		shot.remaining -= elapsed
		shot.position += offset
		if hit or shot.remaining <= 0 then
			active[index] = active[#active]
			table.remove(active)
			if hit then
				table.insert(impacts, { callback = shot.impact, result = hit })
			end
		end
	end
	for _, impact in impacts do
		local success, message = pcall(impact.callback, impact.result)
		if not success then
			warn("CombatKit projectile callback failed", message)
		end
	end
end

function Projectile.Clear(self: Simulator)
	table.clear(self._active)
end

function Projectile.new(world: WorldRoot, limit: number?): Simulator
	local capacity = limit or 128
	assert(capacity >= 1 and capacity < math.huge and capacity % 1 == 0, "Invalid projectile capacity")
	return {
		_world = world,
		_limit = capacity,
		_active = {},
		Launch = Projectile.Launch,
		Step = Projectile.Step,
		Clear = Projectile.Clear,
	}
end

return Projectile
