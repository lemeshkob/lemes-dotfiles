#!/usr/bin/env bash
# Rofi power menu for waybar. Reuses the Mocha rofi theme + a compact override.
# FontAwesome BMP glyphs (no MD surrogate pairs).

lock=""
logout=""
suspend=""
reboot=""
shutdown=""

chosen=$(printf '%s\n%s\n%s\n%s\n%s\n' \
  "$lock  Lock" "$suspend  Suspend" "$logout  Logout" "$reboot  Reboot" "$shutdown  Shutdown" \
  | rofi -dmenu -i -p "Power" -click-to-exit -theme "$HOME/.config/rofi/powermenu.rasi")

case "$chosen" in
  *Lock)     hyprlock ;;
  *Suspend)  systemctl suspend ;;
  *Logout)   hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || loginctl terminate-user "$USER" ;;
  *Reboot)   systemctl reboot ;;
  *Shutdown) systemctl poweroff ;;
esac
