# Installation and first fight

## Open the demo

Install [Rojo](https://rojo.space/docs/v7/getting-started/installation/), then use the root demo project to build the place:

```sh
rojo build demo.project.json -o CombatKitArena.rbxl
```

Open the built place in Roblox Studio and choose **Play** to start the local client. Follow the arena's prompts to practice attacking, using abilities, and timing guard or evade against opponents. Use Studio's **Server & Clients** mode to observe combat from separate clients.

## Set up your project

Map the framework's shared and server code to the same services as the demo's Rojo project. Create one RemoteEvent named `CombatIntent` in ReplicatedStorage. Put this Script in ServerScriptService.

```luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Combat = require(ServerScriptService.CombatKitServer.Combat)
local remote = ReplicatedStorage:WaitForChild("CombatIntent")
assert(remote:IsA("RemoteEvent"))

local combat = Combat.new({ world = workspace, remote = remote })

local function connectPlayer(player)
    player.CharacterAdded:Connect(function(character)
        combat:Register(character)
    end)
    player.CharacterRemoving:Connect(function(character)
        combat:Unregister(character)
    end)
    if player.Character then
        combat:Register(player.Character)
    end
end

Players.PlayerAdded:Connect(connectPlayer)
for _, player in Players:GetPlayers() do
    connectPlayer(player)
end
```

Register a Humanoid model with a HumanoidRootPart to make it a combat participant. Client input should call `remote:FireServer("Attack")`. The server chooses the move and detects the target.

Read the [API reference](api.md) before integrating team rules, abilities or custom movement.
