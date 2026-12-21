--!strict
export type State = {
	combo: number,
	comboUntil: number,
	readyAt: number,
	stunnedUntil: number,
	blockSince: number?,
	dodgeUntil: number,
	cooldowns: { [string]: number },
	statuses: { [string]: number },
}

local Rules = {}

function Rules.new(): State
	return {
		combo = 0,
		comboUntil = 0,
		readyAt = 0,
		stunnedUntil = 0,
		blockSince = nil,
		dodgeUntil = 0,
		cooldowns = {},
		statuses = {},
	}
end

function Rules.advanceCombo(state: State, now: number, count: number): number
	if now >= state.comboUntil then
		state.combo = 0
	end
	state.combo = state.combo % count + 1
	state.comboUntil = now + 1.15
	return state.combo
end

function Rules.defend(state: State, now: number, facing: boolean): string
	if now < state.dodgeUntil then
		return "Dodged"
	end
	local blockSince = state.blockSince
	if facing and blockSince and now >= state.stunnedUntil then
		return if now - blockSince < 0.16 then "Parried" else "Blocked"
	end
	return "Hit"
end

function Rules.stun(state: State, now: number, duration: number)
	state.stunnedUntil = math.max(state.stunnedUntil, now + duration)
	state.blockSince = nil
	state.dodgeUntil = 0
	state.combo = 0
end

export type Bucket = { tokens: number, time: number }

function Rules.consume(bucket: Bucket, now: number): boolean
	bucket.tokens = math.min(10, bucket.tokens + math.max(0, now - bucket.time) * 8)
	bucket.time = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

return table.freeze(Rules)
