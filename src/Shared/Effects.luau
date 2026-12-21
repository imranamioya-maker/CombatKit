--!strict
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Effects = {}

local function anchor(position: Vector3, lifetime: number): Part
	local part = Instance.new("Part")
	part.Name = "CombatKitEffect"
	part.Size = Vector3.one
	part.CFrame = CFrame.new(position)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = workspace
	Debris:AddItem(part, lifetime)
	return part
end

-- Emits a local burst using the engine's built-in particle texture.
function Effects.Burst(position: Vector3, color: Color3)
	local part = anchor(position, 0.6)
	local particles = Instance.new("ParticleEmitter")
	particles.Enabled = false
	particles.Color = ColorSequence.new(color)
	particles.Lifetime = NumberRange.new(0.18, 0.35)
	particles.Rate = 0
	particles.Speed = NumberRange.new(5, 12)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Size = NumberSequence.new(0.25, 0)
	particles.LightEmission = 0.75
	particles.Parent = part
	particles:Emit(10)
end

-- Displays a client-side damage number at the server-reported impact position.
function Effects.Damage(position: Vector3, amount: number)
	local part = anchor(position, 0.65)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(90, 42)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	billboard.MaxDistance = 110
	billboard.AlwaysOnTop = true
	billboard.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(254, 231, 191)
	label.TextStrokeTransparency = 0.3
	label.TextSize = 24
	label.Text = string.format("%g", math.round(amount * 10) / 10)
	label.Parent = billboard
	local tween = TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(billboard, tween, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(label, tween, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

return Effects
