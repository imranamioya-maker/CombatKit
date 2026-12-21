# API reference

`Combat` is loaded from `ServerScriptService.CombatKitServer.Combat`. Create a single owner per combat remote.

| Method | Purpose |
| --- | --- |
| `Combat.new(options)` | Create a server combat instance. Supply `world` and `remote`. |
| `combat:Register(character)` | Add a player character or NPC to the simulation. |
| `combat:Unregister(character)` | Remove the character and its runtime state. Call on character removal. |
| `combat:Request(character, action)` | Send an intent from trusted server code, such as an NPC controller. Returns acceptance and an optional reason. |
| `combat:Destroy()` | Tear down the instance. |

`options.combo` is an ordered list of moves. A move defines `damage`, `windup`, `recovery`, `size` (Vector3), and `offset` (CFrame relative to the attacker). It can also define `stun`, `knockback`, and `ragdoll`. Times use seconds and spatial dimensions use studs.

`options.abilities` maps action names to a move under `attack` and a `cooldown`. To make an ability a projectile, configure `projectileSpeed` and `projectileLifetime` alongside the attack. The default ability action is `Bolt`.

## Network contract

Send a single action name. Built-in combat actions include `Attack`, `BlockStart`, `BlockEnd`, and `Dodge`. Ability keys can be used as action names.

The server can replicate `action`, `hit`, and `projectile` events via the remote. Each event identifies its `kind` and `actor`. Depending on kind, it can also carry `target`, `action`, `outcome`, `amount`, `position`, `velocity` and `lifetime`. Presentation code should tolerate optional values and characters that have streamed out.

## Advanced integration

Provide `authorize(attacker, target)` for enemy and round rules. For example, reject same-team hits and invulnerable targets while leaving NPC eligibility explicit:

```luau
local combat = Combat.new({
    world = workspace,
    remote = remote,
    authorize = function(attacker, target)
        if target:GetAttribute("Invulnerable") == true then
            return false
        end
        local a = Players:GetPlayerFromCharacter(attacker)
        local b = Players:GetPlayerFromCharacter(target)
        return a == nil or b == nil or a.Team == nil or a.Team ~= b.Team
    end,
})
```

Use `validateActor(player, character)` to enforce your game's movement and round eligibility checks on incoming player intents. Keep both callbacks inexpensive and synchronous. Use server-owned progression and loadout state when deciding whether a character may participate.

Subscribe to server output for local animation, sound and hit feedback. UI can predict cosmetic responses for responsiveness, then reconcile when server feedback arrives.

## Status and cooldown helpers

| Method | Purpose |
| --- | --- |
| `combat:ApplyStatus(character, name, duration)` | Add a timed flag for game logic. |
| `combat:HasStatus(character, name)` | Check for an active timed flag. |
| `combat:Stun(character, duration)` | Apply combat stun. |
| `combat:GetCooldown(character, action)` | Read remaining ability cooldown. |

Keep `authorize` and `validateActor` pure and non-yielding. The server can check eligibility again when a remote attack resolves.
