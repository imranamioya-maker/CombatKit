--!strict
-- Pure-Luau unit tests for the timing rules. Run with the Luau CLI from the repository root:
--   luau tests/unit/Rules.spec.luau
local Rules = require("../../src/Server/Rules")

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, message = pcall(body)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. ": " .. tostring(message))
	end
end

local function equal(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

test("new state is idle", function()
	local state = Rules.new()
	equal(state.combo, 0, "combo")
	equal(state.blockSince, nil, "blockSince")
	equal(Rules.defend(state, 10, true), "Hit", "undefended outcome")
end)

test("combo advances, wraps and resets after 1.15 s", function()
	local state = Rules.new()
	equal(Rules.advanceCombo(state, 0, 3), 1, "step 1")
	equal(Rules.advanceCombo(state, 0.5, 3), 2, "step 2")
	equal(Rules.advanceCombo(state, 1.0, 3), 3, "step 3")
	equal(Rules.advanceCombo(state, 1.5, 3), 1, "wraps after the last step")
	equal(Rules.advanceCombo(state, 2.64, 3), 2, "inside the window")
	equal(Rules.advanceCombo(state, 2.64 + 1.15, 3), 1, "resets at the window edge")
end)

test("parry window is 0.16 s, then guard", function()
	local state = Rules.new()
	state.blockSince = 5
	equal(Rules.defend(state, 5.159, true), "Parried", "inside window")
	equal(Rules.defend(state, 5.16, true), "Blocked", "at window edge")
	equal(Rules.defend(state, 9, true), "Blocked", "long guard")
	equal(Rules.defend(state, 5.05, false), "Hit", "guard does not cover the back")
end)

test("dodge beats guard and expires", function()
	local state = Rules.new()
	state.blockSince = 0
	state.dodgeUntil = 1.2
	equal(Rules.defend(state, 1.0, false), "Dodged", "dodge covers every direction")
	equal(Rules.defend(state, 1.2, true), "Blocked", "expired dodge")
end)

test("stun clears guard, dodge and combo and never shortens", function()
	local state = Rules.new()
	state.blockSince = 0
	state.dodgeUntil = 4
	state.combo = 2
	Rules.stun(state, 1, 2)
	equal(state.stunnedUntil, 3, "stun end")
	equal(state.blockSince, nil, "guard cleared")
	equal(state.dodgeUntil, 0, "dodge cleared")
	equal(state.combo, 0, "combo cleared")
	Rules.stun(state, 1.5, 0.1)
	equal(state.stunnedUntil, 3, "shorter stun kept the longer one")
end)

test("stunned defender cannot guard", function()
	local state = Rules.new()
	state.blockSince = 0
	state.stunnedUntil = 2
	equal(Rules.defend(state, 1, true), "Hit", "guard while stunned")
end)

test("token bucket allows a burst of 10, then 8 per second", function()
	local bucket: Rules.Bucket = { tokens = 10, time = 0 }
	for index = 1, 10 do
		equal(Rules.consume(bucket, 0), true, "burst " .. index)
	end
	equal(Rules.consume(bucket, 0), false, "11th packet in the same instant")
	equal(Rules.consume(bucket, 0.125), true, "one token after 0.125 s")
	equal(Rules.consume(bucket, 0.125), false, "no second token")
	equal(Rules.consume(bucket, 100), true, "refills")
	equal(bucket.tokens, 9, "capped at 10 before consuming")
end)

test("token bucket ignores clocks that run backwards", function()
	local bucket: Rules.Bucket = { tokens = 0, time = 10 }
	equal(Rules.consume(bucket, 5), false, "no refill from a negative interval")
end)

test("module is frozen", function()
	equal(table.isfrozen(Rules), true, "frozen")
end)

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("Rules unit tests failed")
end
