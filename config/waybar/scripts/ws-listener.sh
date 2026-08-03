#!/usr/bin/env bash
# Pokes waybar to refresh the workspace buttons the instant Hyprland
# changes workspace — removes the polling lag. Needs: socat.
sig=8
sock="${XDG_RUNTIME_DIR}/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"

command -v socat >/dev/null 2>&1 || { echo "ws-listener: socat not installed" >&2; exit 1; }
[ -S "$sock" ] || { echo "ws-listener: Hyprland event socket not found" >&2; exit 1; }

socat -U - UNIX-CONNECT:"$sock" | while read -r line; do
  case "$line" in
    workspace*|focusedmon*|createworkspace*|destroyworkspace*|moveworkspace*)
      pkill -RTMIN+$sig waybar
      ;;
  esac
done
