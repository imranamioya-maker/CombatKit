--!strict
local Damage = {}

function Damage.apply(humanoid: Humanoid, amount: number): number
	if not (amount > 0 and amount < math.huge) or humanoid.Health <= 0 then
		return 0
	end
	local previous = humanoid.Health
	humanoid:TakeDamage(amount)
	return math.max(0, previous - humanoid.Health)
end

function Damage.heal(humanoid: Humanoid, amount: number): number
	if not (amount > 0 and amount < math.huge) or humanoid.Health <= 0 then
		return 0
	end
	local previous = humanoid.Health
	humanoid.Health = math.min(humanoid.MaxHealth, previous + amount)
	return math.max(0, humanoid.Health - previous)
end

return table.freeze(Damage)
