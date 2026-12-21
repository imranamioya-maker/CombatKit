--!strict
local ServerScriptService = game:GetService("ServerScriptService")
local Arena = require(ServerScriptService.Demo.Arena)
local Hitbox = require(ServerScriptService.CombatKitServer.Hitbox)

-- Synthetic Studio microbenchmark. A frame-time reading from a match measures a different workload.
return function(iterations: number?)
	local count = iterations or 256
	assert(count >= 1 and count <= 2000 and count % 1 == 0, "Use 1-2000 whole iterations")
	local scene = Instance.new("Folder")
	scene.Name = "CombatKitBenchmarkFixtures"
	scene.Parent = workspace
	local ok, report = xpcall(function()
		local origin = Vector3.new(0, 250, 200)
		local source = Arena.CreateFighter(scene, origin, true)
		local expected = Arena.CreateFighter(scene, origin + Vector3.new(0, 0, -4), true)
		for x = -25, 25, 5 do
			if x ~= 0 then
				Arena.CreateFighter(scene, origin + Vector3.new(x, 0, -4), true)
			end
		end
		local frame = CFrame.new(origin + Vector3.new(0, 0, -3))
		local size = Vector3.new(5, 5, 6)
		task.wait()
		local samples = table.create(count)
		for index = 1, count do
			local start = os.clock()
			local targets = Hitbox.Box(workspace, source, frame, size)
			samples[index] = (os.clock() - start) * 1000
			assert(#targets == 1 and targets[1] == expected, "Unexpected benchmark targets")
			if index % 32 == 0 then
				task.wait()
			end
		end
		table.sort(samples)
		return {
			queries = count,
			stationaryTargets = 11,
			medianMilliseconds = samples[math.ceil(count * 0.5)],
			p95Milliseconds = samples[math.ceil(count * 0.95)],
		}
	end, debug.traceback)
	scene:Destroy()
	if not ok then
		error(report, 0)
	end
	return report
end
