#!/usr/bin/env bash
# Static checks, unit tests and builds. Expects the pinned tools on PATH (see install-tools.sh).
set -euo pipefail
types="${COMBATKIT_TYPES:-.tools/globalTypes.d.luau}"

stylua --check src demo tests
selene src demo tests
luau-analyze --mode=strict src/Server/Rules.luau tests/unit/Rules.spec.luau
luau tests/unit/Rules.spec.luau

rojo sourcemap integration.project.json --output sourcemap.json
luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json "--definitions:@roblox=$types" src demo tests/studio

mkdir -p build
rojo build package.project.json -o build/CombatKit.rbxm
rojo build demo.project.json -o build/CombatKit.demo.rbxl
rojo build integration.project.json -o build/CombatKit.integration.rbxlx
