--!strict
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Arena = require(script.Parent.Arena)
local Combat = require(ServerScriptService.CombatKitServer.Combat)

Lighting.ClockTime = 17.4
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(102, 112, 130)
Lighting.OutdoorAmbient = Color3.fromRGB(127, 140, 162)

local fixtures = Instance.new("Folder")
fixtures.Name = "PracticeFixtures"
fixtures.Parent = workspace

Arena.AddSign(
	fixtures,
	Vector3.new(-25, 5.5, -29),
	"TARGET RANGE",
	"Practice your attack chain and Bolt",
	Color3.fromRGB(57, 234, 172)
)
Arena.AddSign(
	fixtures,
	Vector3.new(25, 5.5, -29),
	"SPARRING FLOOR",
	"Time a guard or dodge as the Sentinel attacks",
	Color3.fromRGB(255, 155, 91)
)

local remote = Instance.new("RemoteEvent")
remote.Name = "CombatKitRemote"
remote.Parent = ReplicatedStorage

local combat = Combat.new({
	world = workspace,
	remote = remote,
	authorize = function(actor: Model, target: Model): boolean
		return not (Players:GetPlayerFromCharacter(actor) and Players:GetPlayerFromCharacter(target))
	end,
})

local function addPlayer(player: Player)
	local function register(character: Model)
		character:WaitForChild("Humanoid", 10)
		character:WaitForChild("HumanoidRootPart", 10)
		-- CharacterAdded can fire before the character is parented to the Workspace.
		local deadline = os.clock() + 10
		while
			player.Character == character
			and not character:IsDescendantOf(workspace)
			and os.clock() < deadline
		do
			task.wait()
		end
		if player.Character == character and character:IsDescendantOf(workspace) then
			combat:Register(character)
		end
	end
	player.CharacterAdded:Connect(register)
	player.CharacterRemoving:Connect(function(character)
		combat:Unregister(character)
	end)
	if player.Character then
		task.spawn(register, player.Character)
	end
end

Players.PlayerAdded:Connect(addPlayer)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

local function addFighter(position: Vector3, isDummy: boolean, onSpawn: ((Model, Humanoid) -> ())?)
	local model, humanoid = Arena.CreateFighter(fixtures, position, isDummy)
	combat:Register(model)
	if onSpawn then
		onSpawn(model, humanoid)
	end
	humanoid.Died:Once(function()
		combat:Unregister(model)
		task.delay(2.5, function()
			model:Destroy()
			addFighter(position, isDummy, onSpawn)
		end)
	end)
end

for _, x in { -37, -25, -13 } do
	addFighter(Vector3.new(x, 3, -11), true)
end

-- Samples aggregate server Heartbeat wall time. Profile individual subsystems with MicroProfiler.
local samples = {}
local sampleSeconds = 0
RunService.Heartbeat:Connect(function(delta)
	table.insert(samples, delta * 1000)
	sampleSeconds += delta
	if sampleSeconds < 2 and #samples < 480 then
		return
	end
	table.sort(samples)
	local p95 = samples[math.ceil(#samples * 0.95)]
	remote:SetAttribute("ServerFrameP95Ms", math.floor(p95 * 10 + 0.5) / 10)
	table.clear(samples)
	sampleSeconds = 0
end)

local NPC = require(ServerScriptService.CombatKitServer.NPC)
addFighter(Vector3.new(25, 3, -11), false, function(model, humanoid)
	local nextSwing = 0
	local stop = NPC.Start(model, function(): { Model }
		local targets = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if character and root and root:IsA("BasePart") and root.Position.X > 5 then
				table.insert(targets, character)
			end
		end
		return targets
	end, function()
		-- One strike per 1.4 s outlasts the 1.15 s combo window, giving a steady rhythm to guard or dodge.
		if time() >= nextSwing and combat:Request(model, "Attack") then
			nextSwing = time() + 1.4
		end
	end, { range = 34, attackRange = 4.5, interval = 0.25 })
	humanoid.Died:Once(stop)
end)
