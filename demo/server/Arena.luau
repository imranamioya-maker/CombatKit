--!strict
local Arena = {}

local function bodyPart(model: Model, name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = name == "Torso"
	part.CanTouch = false
	part.Massless = name ~= "HumanoidRootPart"
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function joint(name: string, part0: Part, part1: Part)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = part0.CFrame:ToObjectSpace(part1.CFrame)
	motor.Parent = part0
end

function Arena.CreateFighter(parent: Instance, position: Vector3, isDummy: boolean): (Model, Humanoid)
	local model = Instance.new("Model")
	model.Name = if isDummy then "Training Dummy" else "Sparring Sentinel"
	local metal = Color3.fromRGB(36, 48, 61)
	local trim = if isDummy then Color3.fromRGB(57, 234, 172) else Color3.fromRGB(255, 155, 91)
	local root = bodyPart(model, "HumanoidRootPart", Vector3.new(2, 2, 1), position, metal)
	root.Transparency = 1
	root.CanQuery = false
	root.Anchored = isDummy
	local torso = bodyPart(model, "Torso", Vector3.new(2, 2, 1), position, metal)
	local head = bodyPart(model, "Head", Vector3.new(1.35, 1, 1), position + Vector3.new(0, 1.5, 0), trim)
	joint("RootJoint", root, torso)
	joint("Neck", torso, head)
	for _, side in { "Left", "Right" } do
		local direction = if side == "Left" then -1 else 1
		local arm = bodyPart(
			model,
			side .. " Arm",
			Vector3.new(0.8, 2, 1),
			position + Vector3.new(direction * 1.4, 0, 0),
			trim
		)
		local leg = bodyPart(
			model,
			side .. " Leg",
			Vector3.new(0.9, 2, 1),
			position + Vector3.new(direction * 0.5, -2, 0),
			metal
		)
		joint(side .. " Shoulder", torso, arm)
		joint(side .. " Hip", torso, leg)
	end
	local plate = bodyPart(
		model,
		"ChestPlate",
		Vector3.new(1.25, 0.25, 0.08),
		position + Vector3.new(0, 0.33, -0.54),
		trim
	)
	plate.Material = Enum.Material.Neon
	plate.CanQuery = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = plate
	weld.Parent = plate
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.MaxHealth = if isDummy then 160 else 100
	humanoid.Health = humanoid.MaxHealth
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.WalkSpeed = if isDummy then 0 else 11
	humanoid.AutoRotate = not isDummy
	humanoid.Parent = model
	model.PrimaryPart = root
	model.Parent = parent
	if not root.Anchored then
		root:SetNetworkOwner(nil)
	end
	return model, humanoid
end

function Arena.AddSign(parent: Instance, position: Vector3, title: string, subtitle: string, accent: Color3)
	local board = Instance.new("Part")
	board.Name = title
	board.Size = Vector3.new(20, 3.8, 0.35)
	board.CFrame = CFrame.new(position) * CFrame.Angles(0, math.pi, 0)
	board.Anchored = true
	board.CanCollide = false
	board.CanQuery = false
	board.Color = Color3.fromRGB(20, 29, 41)
	board.Parent = parent
	local gui = Instance.new("SurfaceGui")
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.Parent = board
	for index, copy in { title, subtitle } do
		local label = Instance.new("TextLabel")
		label.Name = if index == 1 then "Title" else "Subtitle"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 0.5)
		label.Position = UDim2.fromScale(0, (index - 1) * 0.5)
		label.Text = copy
		label.TextColor3 = if index == 1 then accent else Color3.fromRGB(207, 219, 229)
		label.Font = if index == 1 then Enum.Font.GothamBold else Enum.Font.Gotham
		label.TextSize = if index == 1 then 33 else 22
		label.Parent = gui
	end
end

return Arena
