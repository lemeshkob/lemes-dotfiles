#!/usr/bin/env bash
# Per-workspace state for waybar custom buttons.
# Safe on Hyprland 0.55 Lua-dispatch builds. Usage: ws.sh <id>
id="$1"
active=$(hyprctl activeworkspace 2>/dev/null | awk 'NR==1 {print $3; exit}')

if [ "$active" = "$id" ]; then
  printf '{"text":"%s","class":"active"}\n' "$id"
elif hyprctl workspaces 2>/dev/null | grep -q "workspace ID $id "; then
  printf '{"text":"%s","class":"occupied"}\n' "$id"
else
  printf '{"text":"%s","class":"empty"}\n' "$id"
fi
