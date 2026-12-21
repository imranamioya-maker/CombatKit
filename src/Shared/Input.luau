--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Input = {}

type Binding = { name: string, label: string, keyboard: Enum.KeyCode, gamepad: Enum.KeyCode, offset: Vector2 }
local bindings: { Binding } = {
	{
		name = "Attack",
		label = "Strike",
		keyboard = Enum.KeyCode.MouseLeftButton,
		gamepad = Enum.KeyCode.ButtonR2,
		offset = Vector2.new(-15, -105),
	},
	{
		name = "Block",
		label = "Guard",
		keyboard = Enum.KeyCode.F,
		gamepad = Enum.KeyCode.ButtonL2,
		offset = Vector2.new(-88, -105),
	},
	{
		name = "Dodge",
		label = "Dodge",
		keyboard = Enum.KeyCode.Q,
		gamepad = Enum.KeyCode.ButtonB,
		offset = Vector2.new(-88, -173),
	},
	{
		name = "Bolt",
		label = "Bolt",
		keyboard = Enum.KeyCode.E,
		gamepad = Enum.KeyCode.ButtonY,
		offset = Vector2.new(-15, -173),
	},
}

-- Mounts a local InputContext and touch controls. Call the returned function to unbind.
function Input.Bind(send: (string) -> (), parent: PlayerGui?): () -> ()
	local playerGui = parent or (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatKitControls"
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local function updateGui()
		gui.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	updateGui()
	local connections: { RBXScriptConnection } = {
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateGui),
	}
	local context = Instance.new("InputContext")
	context.Name = "CombatKitInput"
	context.Priority = 100
	context.Sink = false
	local guarding = false
	for _, definition in bindings do
		local action = Instance.new("InputAction")
		action.Name = definition.name
		action.Type = Enum.InputActionType.Bool
		action.Parent = context
		for _, key in { definition.keyboard, definition.gamepad } do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end

		local button = Instance.new("TextButton")
		button.Name = definition.name
		button.AnchorPoint = Vector2.one
		button.Position = UDim2.new(1, definition.offset.X, 1, definition.offset.Y)
		button.Size = UDim2.fromOffset(65, 52)
		button.BackgroundColor3 = Color3.fromRGB(20, 32, 42)
		button.TextColor3 = Color3.fromRGB(232, 249, 250)
		button.Font = Enum.Font.GothamBold
		button.TextSize = 15
		button.Text = definition.label
		button.Selectable = false
		button.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = button
		local touch = Instance.new("InputBinding")
		touch.UIButton = button
		touch.Parent = action

		table.insert(
			connections,
			action.Pressed:Connect(function()
				if definition.name == "Block" then
					guarding = true
					send("BlockStart")
				else
					send(definition.name)
				end
			end)
		)
		if definition.name == "Block" then
			table.insert(
				connections,
				action.Released:Connect(function()
					guarding = false
					send("BlockEnd")
				end)
			)
		end
	end
	context.Parent = ReplicatedStorage
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		context:Destroy()
		gui:Destroy()
		if guarding then
			guarding = false
			send("BlockEnd")
		end
	end
end

return Input
