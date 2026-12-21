--!strict
-- Client-side ingress checks against the demo's server. Run during a Studio Play session on the CLIENT:
--   return require(game.ReplicatedStorage.CombatKitTests.RemoteIngress)()
-- Requires the demo Bootstrap to have registered the local character. Takes about ten seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

return function(): string
	local instance = ReplicatedStorage:WaitForChild("CombatKitRemote", 10)
	assert(instance and instance:IsA("RemoteEvent"), "CombatKitRemote is missing")
	local remote = instance :: RemoteEvent
	local player = Players.LocalPlayer
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	assert(root and root:IsA("BasePart"), "Character has no HumanoidRootPart")
	-- Stand in the target range, away from the sparring NPC, so nothing stuns the character.
	character:PivotTo(CFrame.new(-25, 4, 4))
	local seen: { string } = {}
	local connection = remote.OnClientEvent:Connect(function(packet: any)
		if type(packet) == "table" and packet.kind == "action" and packet.actor == player.Character then
			table.insert(seen, tostring(packet.action))
		end
	end)
	local results: { string } = {}
	local failures = 0
	local function check(label: string, passed: boolean)
		if not passed then
			failures += 1
		end
		table.insert(results, (if passed then "PASS " else "FAIL ") .. label)
	end

	task.wait(1.5) -- refill the token bucket
	local fire = remote.FireServer :: any
	fire(remote, 123)
	fire(remote, {})
	fire(remote, "Attack", "extra")
	fire(remote, string.rep("A", 40))
	fire(remote, "Unknown")
	fire(remote)
	fire(remote, { action = "Attack" })
	task.wait(0.6)
	check(string.format("malformed payloads produce no actions (%d seen)", #seen), #seen == 0)

	task.wait(1.5)
	remote:FireServer("Attack")
	task.wait(0.6)
	check("well-formed Attack is accepted", seen[#seen] == "Attack")

	task.wait(1.5)
	local before = #seen
	for _ = 1, 12 do
		remote:FireServer("Nonexistent")
	end
	remote:FireServer("Dodge")
	task.wait(0.4)
	check("Dodge rejected while the token bucket is empty", #seen == before)
	remote:FireServer("Dodge")
	task.wait(0.4)
	check("Dodge accepted after the bucket refills", #seen == before + 1 and seen[#seen] == "Dodge")

	task.wait(1)
	remote:FireServer("BlockStart")
	task.wait(0.5)
	remote:FireServer("Attack")
	task.wait(0.3)
	check("Attack rejected while guarding", seen[#seen] == "BlockStart")
	remote:FireServer("BlockEnd")
	task.wait(0.1)
	remote:FireServer("Attack")
	task.wait(0.3)
	check("Attack accepted after BlockEnd", seen[#seen] == "Attack")

	connection:Disconnect()
	local summary = string.format(
		"%d/%d ingress checks passed\n%s",
		#results - failures,
		#results,
		table.concat(results, "\n")
	)
	assert(failures == 0, summary)
	return summary
end
