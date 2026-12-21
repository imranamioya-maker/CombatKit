# Architecture research

| Project | Architecture | Implication for CombatKit |
| --- | --- | --- |
| [Knit](https://github.com/Sleitnick/Knit/blob/main/docs/intro.md) | Organizes a whole game around services and controllers with declarative networking. The project is archived. | Keep combat bootstrapping explicit so games can integrate it alongside an existing service framework. |
| [NevermoreEngine](https://github.com/Quenty/NevermoreEngine) | A reusable ecosystem of modules shared across client and server. | Keep the combat systems accessible as ModuleScripts with a narrow composition boundary. |
| [Matter](https://matter-ecs.github.io/matter/) | Models game state using components and systems. | Let an existing ECS own game-wide entities and call combat through an adapter. |

Roblox's [client-server boundary guide](https://create.roblox.com/docs/scripting/security/client-server-boundary) identifies common combat problems: validating timing, permission to attack, alive state, aim data and rate of requests. Its [streaming guide](https://create.roblox.com/docs/workspace/streaming/techniques) explains why client queries can miss geometry that has streamed out. Taken together, these favor server-owned hit and damage decisions and client-only presentation.

The [Luau type system](https://luau.org/typecheck) supports strict checking and explicit API types. [Rojo project files](https://rojo.space/docs/v7/project-format/) keep the installation hierarchy reviewable alongside the source.

CombatKit's scope is combat policy and simulation. Integrators retain control of character spawning, teams, persistence, progression, animation ownership and game-specific presentation. This review informed the architecture. No source was copied.
