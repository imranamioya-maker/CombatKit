--!strict
export type Attack = {
	read damage: number,
	read windup: number,
	read recovery: number,
	read size: Vector3,
	read offset: CFrame,
	read stun: number?,
	read knockback: number?,
	read ragdoll: number?,
}

export type Ability = {
	read attack: Attack,
	read cooldown: number,
	read projectileSpeed: number?,
	read projectileLifetime: number?,
}

local function attack(
	damage: number,
	windup: number,
	recovery: number,
	stun: number,
	knockback: number,
	ragdoll: number?
): Attack
	local value: Attack = {
		damage = damage,
		windup = windup,
		recovery = recovery,
		size = Vector3.new(5, 5, 6),
		offset = CFrame.new(0, 0, -3),
		stun = stun,
		knockback = knockback,
		ragdoll = ragdoll,
	}
	table.freeze(value)
	return value
end

local Config = {}
local combo: { Attack } = {
	attack(10, 0.12, 0.24, 0.16, 0),
	attack(14, 0.15, 0.25, 0.18, 0),
	attack(22, 0.22, 0.44, 0.65, 33, 0.65),
}
local bolt: Ability = {
	attack = attack(25, 0.23, 0.32, 0.24, 18),
	cooldown = 3,
	projectileSpeed = 85,
	projectileLifetime = 1.2,
}
local abilities: { [string]: Ability } = { Bolt = bolt }
table.freeze(combo)
table.freeze(bolt)
table.freeze(abilities)
Config.combo = combo
Config.abilities = abilities

function Config.isBounded(value: number, minimum: number, maximum: number): boolean
	return value >= minimum and value <= maximum
end

function Config.copyAttack(value: Attack): Attack
	local bounded = Config.isBounded
	assert(bounded(value.damage, 0, 10000), "damage out of range")
	assert(bounded(value.windup, 0, 10), "windup out of range")
	assert(bounded(value.recovery, 0.05, 10), "recovery out of range")
	assert(bounded(value.stun or 0, 0, 15), "stun out of range")
	assert(bounded(value.knockback or 0, 0, 150), "knockback out of range")
	assert(bounded(value.ragdoll or 0, 0, 10), "ragdoll out of range")
	assert(
		bounded(value.size.X, 0.1, 60) and bounded(value.size.Y, 0.1, 60) and bounded(value.size.Z, 0.1, 60),
		"hitbox size out of range"
	)
	for _, component in { value.offset:GetComponents() } do
		assert(bounded(component, -60, 60), "hitbox offset out of range")
	end
	local copy: Attack = table.clone(value)
	table.freeze(copy)
	return copy
end

return table.freeze(Config)
