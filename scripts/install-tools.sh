#!/usr/bin/env bash
# Installs the pinned Linux toolchain used by CI into $1 (default: ./.tools/bin).
set -euo pipefail
dest="${1:-.tools/bin}"
mkdir -p "$dest"
tmp="$(mktemp -d)"
fetch() { # name url
	curl -fsSL --retry 3 -o "$tmp/$1.zip" "$2"
	unzip -oq "$tmp/$1.zip" -d "$tmp/$1"
}
fetch rojo https://github.com/rojo-rbx/rojo/releases/download/v7.8.1/rojo-7.8.1-linux-x86_64.zip
fetch stylua https://github.com/JohnnyMorganz/StyLua/releases/download/v2.7.0/stylua-linux-x86_64.zip
fetch selene https://github.com/Kampfkarren/selene/releases/download/0.33.0/selene-0.33.0-linux.zip
fetch luau https://github.com/luau-lang/luau/releases/download/0.751/luau-ubuntu.zip
fetch luau-lsp https://github.com/JohnnyMorganz/luau-lsp/releases/download/1.71.0/luau-lsp-linux-x86_64.zip
find "$tmp" -type f \( -name rojo -o -name stylua -o -name selene -o -name luau -o -name luau-analyze -o -name luau-lsp \) \
	-exec install -m 755 {} "$dest" \;
curl -fsSL --retry 3 -o "$dest/../globalTypes.d.luau" \
	https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau
rm -rf "$tmp"
ls "$dest"
