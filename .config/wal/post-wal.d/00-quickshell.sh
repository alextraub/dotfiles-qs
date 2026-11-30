#!/bin/sh
# The shell's colors file, ~/.config/quickshell/colors.json: pywal16's palette rendered from
# templates/quickshell-colors.json, as flat "name": "#rrggbb" pairs (background, foreground,
# cursor, color0..color15). The shell restyles as soon as it changes, and other configs
# that read colors directly (Hyprland's wal.lua) read this file too.
#
# Named to sort first: post-wal.sh runs hooks in name order, and hooks that reload those
# other apps must find the new file already in place.

rendered="${XDG_CACHE_HOME:-$HOME/.cache}/wal/quickshell-colors.json"
target="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/colors.json"

[ -f "$rendered" ] || exit 0
mkdir -p "$(dirname "$target")"
# Written next to the target and renamed over it, so readers never see a half-written file.
cp "$rendered" "$target.tmp" && mv "$target.tmp" "$target"
exit 0
