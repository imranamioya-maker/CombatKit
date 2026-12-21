--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local Damage = require(script.Parent.Damage)
local Hitbox = require(script.Parent.Hitbox)
local Knockback = require(script.Parent.Knockback)
local Projectile = require(script.Parent.Projectile)
local Ragdoll = require(script.Parent.Ragdoll)
local Rules = require(script.Parent.Rules)

export type Options = {
	world: WorldRoot,
	remote: RemoteEvent,
	authorize: ((Model, Model) -> boolean)?,
	validateActor: ((Player, Model) -> boolean)?,
	combo: { Config.Attack }?,
	abilities: { [string]: Config.Ability }?,
}

type Action = {
	name: string,
	attack: Config.Attack,
	ability: Config.Ability?,
	due: number,
	player: Player?,
}

type Entry = {
	humanoid: Humanoid,
	root: BasePart,
	state: Rules.State,
	connections: { RBXScriptConnection },
}

type Packet = {
	kind: string,
	actor: Model,
	target: Model?,
	action: string?,
	outcome: string?,
	amount: number?,
	position: Vector3?,
	velocity: Vector3?,
	lifetime: number?,
	combo: number?,
}

type Data = {
	_world: WorldRoot,
	_remote: RemoteEvent,
	_authorize: ((Model, Model) -> boolean)?,
	_validateActor: ((Player, Model) -> boolean)?,
	_combo: { Config.Attack },
	_abilities: { [string]: Config.Ability },
	_entries: { [Model]: Entry },
	_pending: { [Model]: Action },
	_buckets: { [Player]: Rules.Bucket },
	_connections: { RBXScriptConnection },
	_projectiles: typeof(Projectile.new(workspace)),
	_closed: boolean,
}

local Combat = {}
Combat.__index = Combat
export type Service = typeof(setmetatable({} :: Data, Combat))

local INGRESS: { [RemoteEvent]: boolean } = setmetatable({}, { __mode = "k" })
local RESERVED = table.freeze({ Attack = true, BlockStart = true, BlockEnd = true, Dodge = true })
local MAX_TARGETS = 8
local MAX_STATUSES = 32

local function isAlive(entry: Entry?, character: Model, world: WorldRoot): boolean
	return entry ~= nil
		and entry.humanoid.Health > 0
		and entry.humanoid.Parent == character
		and entry.root.Parent == character
		and character:IsDescendantOf(world)
end

local function safePolicy<T, U>(callback: (T, U) -> boolean, first: T, second: U): boolean
	local thread = coroutine.create(callback)
	local ok, decision = coroutine.resume(thread, first, second)
	if coroutine.status(thread) ~= "dead" then
		if coroutine.status(thread) == "suspended" then
			pcall(task.cancel, thread)
		end
		warn("CombatKit policy callbacks must not yield")
		return false
	end
	if not ok then
		warn("CombatKit policy callback failed:", decision)
		return false
	end
	return decision == true
end

local function canAct(self: Service, player: Player?, character: Model): boolean
	if player == nil then
		return true
	end
	if player.Parent ~= Players or player.Character ~= character then
		return false
	end
	local validateActor = self._validateActor
	return validateActor == nil or safePolicy(validateActor, player, character)
end

local function emit(self: Service, packet: Packet)
	local position = packet.position
	if not position then
		return
	end
	for _, observer in Players:GetPlayers() do
		local character = observer.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			character == packet.actor
			or (packet.target ~= nil and character == packet.target)
			or (root and root:IsA("BasePart") and (root.Position - position).Magnitude <= 180)
		then
			self._remote:FireClient(observer, packet)
		end
	end
end

function Combat.Unregister(self: Service, character: Model)
	local entry = self._entries[character]
	if not entry then
		return
	end
	self._entries[character] = nil
	self._pending[character] = nil
	for _, connection in entry.connections do
		connection:Disconnect()
	end
end

function Combat.Register(self: Service, character: Model): boolean
	if self._closed or not character:IsDescendantOf(self._world) then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	local existing = self._entries[character]
	if existing and existing.humanoid == humanoid and existing.root == root then
		return true
	end
	self:Unregister(character)
	self._entries[character] = {
		humanoid = humanoid,
		root = root,
		state = Rules.new(),
		connections = {
			humanoid.Died:Connect(function()
				self:Unregister(character)
			end),
			character.AncestryChanged:Connect(function()
				if not character:IsDescendantOf(self._world) then
					self:Unregister(character)
				end
			end),
			character.ChildRemoved:Connect(function(child)
				if child == humanoid or child == root then
					self:Unregister(character)
				end
			end),
		},
	}
	return true
end

function Combat.Stun(self: Service, character: Model, duration: number): boolean
	local entry = self._entries[character]
	if not entry or not Config.isBounded(duration, 0.001, 15) then
		return false
	end
	Rules.stun(entry.state, time(), duration)
	self._pending[character] = nil
	return true
end

function Combat.ApplyStatus(self: Service, character: Model, name: string, duration: number): boolean
	local entry = self._entries[character]
	if not entry or #name == 0 or #name > 40 or not Config.isBounded(duration, 0.001, 3600) then
		return false
	end
	local now = time()
	local statuses = entry.state.statuses
	local active = 0
	for key, untilTime in statuses do
		if untilTime > now then
			active += 1
		else
			statuses[key] = nil
		end
	end
	local current = statuses[name]
	if not current and active >= MAX_STATUSES then
		return false
	end
	statuses[name] = math.max(current or 0, now + duration)
	return true
end

function Combat.HasStatus(self: Service, character: Model, name: string): boolean
	local entry = self._entries[character]
	return entry ~= nil and (entry.state.statuses[name] or 0) > time()
end

function Combat.GetCooldown(self: Service, character: Model, name: string): number
	local entry = self._entries[character]
	return if entry then math.max(0, (entry.state.cooldowns[name] or 0) - time()) else 0
end

local function hit(
	self: Service,
	character: Model,
	original: Entry,
	target: Model,
	attack: Config.Attack,
	source: Vector3,
	action: string
): boolean
	local defender = self._entries[target]
	if character == target or not defender or not isAlive(defender, target, self._world) then
		return false
	end
	local authorize = self._authorize
	if authorize and not safePolicy(authorize, character, target) then
		return false
	end
	local displacement = source - defender.root.Position
	local planar = Vector3.new(displacement.X, 0, displacement.Z)
	local facing = planar.Magnitude < 0.01 or defender.root.CFrame.LookVector:Dot(planar.Unit) >= 0.35
	local outcome = Rules.defend(defender.state, time(), facing)
	local amount = 0
	if outcome == "Parried" then
		if self._entries[character] == original then
			self:Stun(character, 0.55)
		end
	elseif outcome == "Blocked" then
		amount = Damage.apply(defender.humanoid, attack.damage * 0.2)
	elseif outcome == "Hit" then
		amount = Damage.apply(defender.humanoid, attack.damage)
		if amount > 0 and defender.humanoid.Health > 0 then
			local stun = math.max(attack.stun or 0, attack.ragdoll or 0)
			if stun > 0 then
				self:Stun(target, stun)
			end
			local force = attack.knockback or 0
			if force > 0 then
				local direction = if planar.Magnitude > 0.01
					then -planar.Unit
					else original.root.CFrame.LookVector
				Knockback.Apply(target, direction * force + Vector3.new(0, force * 0.23, 0))
			end
			local ragdoll = attack.ragdoll or 0
			if ragdoll > 0 then
				Ragdoll.Apply(target, ragdoll)
			end
		end
	end
	emit(self, {
		kind = "hit",
		actor = character,
		target = target,
		action = action,
		outcome = outcome,
		amount = amount,
		position = defender.root.Position,
	})
	return true
end

local function resolve(self: Service, character: Model, action: Action)
	local entry = self._entries[character]
	if
		not entry
		or not isAlive(entry, character, self._world)
		or time() < entry.state.stunnedUntil
		or not canAct(self, action.player, character)
	then
		return
	end
	local cframe = entry.root.CFrame
	local ability = action.ability
	if ability and ability.projectileSpeed then
		local origin = cframe.Position
		local velocity = cframe.LookVector * ability.projectileSpeed
		local lifetime = ability.projectileLifetime or 1.2
		local launched = self._projectiles:Launch(
			character,
			origin,
			velocity,
			lifetime,
			function(result: RaycastResult)
				if
					self._entries[character] ~= entry
					or not isAlive(entry, character, self._world)
					or not canAct(self, action.player, character)
				then
					return
				end
				local current: Instance? = result.Instance
				while current and current ~= self._world do
					if current:IsA("Model") and self._entries[current] then
						hit(
							self,
							character,
							entry,
							current,
							action.attack,
							result.Position - velocity.Unit,
							action.name
						)
						break
					end
					current = current.Parent
				end
			end
		)
		if launched then
			emit(self, {
				kind = "projectile",
				actor = character,
				action = action.name,
				position = origin,
				velocity = velocity,
				lifetime = lifetime,
			})
		end
		return
	end

	debug.profilebegin("CombatKit.MeleeQuery")
	local targets = Hitbox.Box(self._world, character, cframe * action.attack.offset, action.attack.size)
	debug.profileend()
	local count = 0
	for _, target in targets do
		if hit(self, character, entry, target, action.attack, cframe.Position, action.name) then
			count += 1
			if entry.state.stunnedUntil > time() or count >= MAX_TARGETS then
				break
			end
		end
	end
end

local function request(self: Service, character: Model, action: string, player: Player?): (boolean, string?)
	local entry = self._entries[character]
	if
		self._closed
		or not entry
		or not isAlive(entry, character, self._world)
		or not canAct(self, player, character)
	then
		return false, "Unavailable"
	end
	local state = entry.state
	local now = time()
	if action == "BlockEnd" then
		state.blockSince = nil
		return true, nil
	end
	if now < state.stunnedUntil or now < state.readyAt then
		return false, "Busy"
	end
	if action == "BlockStart" then
		if state.blockSince then
			return false, "AlreadyBlocking"
		end
		state.blockSince = now
		-- Lock the initial commitment so block toggling cannot refresh parry on every packet.
		state.readyAt = now + 0.38
	elseif action == "Dodge" then
		state.blockSince = nil
		state.dodgeUntil = now + 0.2
		state.readyAt = now + 0.7
	else
		local attack: Config.Attack
		local ability: Config.Ability? = nil
		if state.blockSince then
			return false, "Blocking"
		end
		if action == "Attack" then
			attack = self._combo[Rules.advanceCombo(state, now, #self._combo)]
		else
			ability = self._abilities[action]
			if not ability then
				return false, "UnknownAction"
			end
			if now < (state.cooldowns[action] or 0) then
				return false, "Cooldown"
			end
			attack = ability.attack
			state.cooldowns[action] = now + ability.cooldown
		end
		state.readyAt = now + attack.windup + attack.recovery
		self._pending[character] =
			{ name = action, attack = attack, ability = ability, due = now + attack.windup, player = player }
	end
	emit(self, {
		kind = "action",
		actor = character,
		action = action,
		position = entry.root.Position,
		combo = if action == "Attack" then state.combo else nil,
	})
	return true, nil
end

function Combat.Request(self: Service, character: Model, action: string): (boolean, string?)
	return request(self, character, action, nil)
end

function Combat.Destroy(self: Service)
	if self._closed then
		return
	end
	self._closed = true
	INGRESS[self._remote] = nil
	for _, connection in self._connections do
		connection:Disconnect()
	end
	for character in self._entries do
		self:Unregister(character)
	end
	self._projectiles:Clear()
	table.clear(self._pending)
	table.clear(self._buckets)
end

function Combat.new(options: Options): Service
	assert(RunService:IsServer(), "Combat must be started on the server")
	assert(not INGRESS[options.remote], "RemoteEvent already bound to CombatKit")

	local combo = {}
	for _, attack in options.combo or Config.combo do
		table.insert(combo, Config.copyAttack(attack))
	end
	assert(#combo >= 1 and #combo <= 16, "Expected 1–16 combo steps")

	local abilities: { [string]: Config.Ability } = {}
	for name, ability in options.abilities or Config.abilities do
		assert(
			name:match("^[%a][%w_]*$") and #name <= 32 and not (RESERVED :: { [string]: boolean })[name],
			"Invalid or reserved ability name"
		)
		assert(Config.isBounded(ability.cooldown, 0.05, 3600), "cooldown out of range")
		if ability.projectileSpeed then
			assert(Config.isBounded(ability.projectileSpeed, 1, 500), "projectileSpeed out of range")
			assert(
				Config.isBounded(ability.projectileLifetime or 1.2, 0.01, 10),
				"projectileLifetime out of range"
			)
		end
		local copy: Config.Ability = {
			attack = Config.copyAttack(ability.attack),
			cooldown = ability.cooldown,
			projectileSpeed = ability.projectileSpeed,
			projectileLifetime = ability.projectileLifetime,
		}
		table.freeze(copy)
		abilities[name] = copy
	end

	local self: Service = setmetatable({
		_world = options.world,
		_remote = options.remote,
		_authorize = options.authorize,
		_validateActor = options.validateActor,
		_combo = combo,
		_abilities = abilities,
		_entries = {},
		_pending = {},
		_buckets = {},
		_connections = {},
		_projectiles = Projectile.new(options.world),
		_closed = false,
	}, Combat)
	INGRESS[options.remote] = true

	table.insert(
		self._connections,
		options.remote.OnServerEvent:Connect(function(player: Player, action: unknown, ...)
			local now = time()
			local bucket = self._buckets[player]
			if not bucket then
				bucket = { tokens = 10, time = now }
				self._buckets[player] = bucket
			end
			local character = player.Character
			local allowed = Rules.consume(bucket, now)
			if not character or type(action) ~= "string" or #action > 32 or select("#", ...) ~= 0 then
				return
			end
			if action == "BlockEnd" then
				-- Release remains safe when throttled, and never invokes game policies or emits.
				local entry = self._entries[character]
				if entry then
					entry.state.blockSince = nil
				end
				return
			end
			if allowed and ((RESERVED :: { [string]: boolean })[action] or self._abilities[action]) then
				request(self, character, action, player)
			end
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._buckets[player] = nil
			local character = player.Character
			if character then
				self:Unregister(character)
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local now = time()
			self._projectiles:Step(dt)
			for character, action in self._pending do
				if now >= action.due then
					self._pending[character] = nil
					resolve(self, character, action)
				end
			end
		end)
	)

	return self
end

return table.freeze(Combat)
