--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local shared = ReplicatedStorage:WaitForChild("CombatKit")
local Effects = require(shared.Effects)
local Input = require(shared.Input)
local instance = ReplicatedStorage:WaitForChild("CombatKitRemote")
assert(instance:IsA("RemoteEvent"))
local remote = instance
local player = Players.LocalPlayer
local mint = Color3.fromRGB(57, 234, 172)
local orange = Color3.fromRGB(255, 155, 91)
local offWhite = Color3.fromRGB(221, 233, 240)

local gui = Instance.new("ScreenGui")
gui.Name = "CombatKitTraining"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "CombatReadout"
panel.Position = UDim2.fromOffset(16, 12)
panel.Size = UDim2.fromOffset(236, 119)
panel.BackgroundColor3 = Color3.fromRGB(19, 29, 41)
panel.BackgroundTransparency = 0.12
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel

local function row(name: string, content: string, y: number, fontSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(12, y)
	label.Size = UDim2.new(1, -24, 0, 23)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = if name == "Title" then Enum.Font.GothamBold else Enum.Font.GothamMedium
	label.Text = content
	label.TextSize = fontSize
	label.TextColor3 = color
	label.Parent = panel
	return label
end

row("Title", "CombatKit Training", 7, 16, mint)
local controls = row("Controls", "", 34, 12, offWhite)
local status = row("Status", "Choose a training station", 58, 13, offWhite)
local timing = row("Timing", "Measuring server frame time", 87, 12, offWhite)

local function updateControls()
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		controls.Text = "Use the combat buttons"
	elseif preferred == Enum.PreferredInput.Gamepad then
		controls.Text = "R2 Attack  L2 Guard  B Dodge  Y Bolt"
	else
		controls.Text = "LMB Attack  F Guard  Q Dodge  E Bolt"
	end
end

local function updateTiming()
	local value = remote:GetAttribute("ServerFrameP95Ms")
	if typeof(value) == "number" then
		timing.Text = string.format("Server frame p95 %.1f ms", value)
	end
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateControls)
remote:GetAttributeChangedSignal("ServerFrameP95Ms"):Connect(updateTiming)
updateControls()
updateTiming()

local unbind = Input.Bind(function(action: string)
	remote:FireServer(action)
end)
script.Destroying:Connect(unbind)

local function trail(actor: Model?, position: Vector3, velocity: Vector3, lifetime: number)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = if actor then { actor } else {}
	local collision = workspace:Raycast(position, velocity * lifetime, params)
	if collision and velocity.Magnitude > 0 then
		lifetime = math.min(lifetime, collision.Distance / velocity.Magnitude)
	end
	local orb = Instance.new("Part")
	orb.Name = "CombatKitBolt"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * 0.8
	orb.Material = Enum.Material.Neon
	orb.Color = mint
	orb.CanCollide = false
	orb.CanTouch = false
	orb.CanQuery = false
	orb.Anchored = true
	orb.Position = position
	orb.Parent = workspace
	local animation = TweenService:Create(orb, TweenInfo.new(lifetime, Enum.EasingStyle.Linear), {
		Position = position + velocity * lifetime,
	})
	animation:Play()
	Debris:AddItem(orb, lifetime)
end

remote.OnClientEvent:Connect(function(packet)
	if packet.kind == "hit" and typeof(packet.position) == "Vector3" then
		local color = if packet.outcome == "Hit" then orange else mint
		Effects.Burst(packet.position, color)
		if typeof(packet.amount) == "number" and packet.amount > 0 then
			Effects.Damage(packet.position, packet.amount)
		end
		if packet.actor == player.Character or packet.target == player.Character then
			local suffix = if typeof(packet.amount) == "number" and packet.amount > 0
				then string.format("  •  %.0f damage", packet.amount)
				else ""
			status.Text = tostring(packet.outcome) .. suffix
		end
	elseif packet.kind == "action" and packet.actor == player.Character then
		local labels = {
			Attack = "Strike",
			Bolt = "Bolt",
			Dodge = "Dodge",
			BlockStart = "Guard raised",
			BlockEnd = "Guard lowered",
		}
		status.Text = labels[packet.action] or status.Text
	elseif
		packet.kind == "projectile"
		and typeof(packet.position) == "Vector3"
		and typeof(packet.velocity) == "Vector3"
		and typeof(packet.lifetime) == "number"
		and packet.lifetime > 0
	then
		trail(packet.actor, packet.position, packet.velocity, packet.lifetime)
	end
end)
