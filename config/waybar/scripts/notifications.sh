#!/usr/bin/env bash
# Notification indicator for waybar via dunstctl.
# Shows nothing when clear, a count when notifications wait, a slashed bell on DND.
command -v dunstctl >/dev/null 2>&1 || { echo '{"text": "", "alt": "none"}'; exit 0; }

paused=$(dunstctl is-paused 2>/dev/null)
count=$(dunstctl count waiting 2>/dev/null)
[ -z "$count" ] && count=0

if [ "$paused" = "true" ]; then
  printf '{"text": "", "alt": "dnd", "class": "dnd", "tooltip": "Do Not Disturb (%s waiting)"}\n' "$count"
elif [ "$count" -gt 0 ]; then
  printf '{"text": "%s", "alt": "notification", "class": "notification", "tooltip": "%s notification(s)"}\n' "$count" "$count"
else
  printf '{"text": "", "alt": "none", "class": "none", "tooltip": "No new notifications"}\n'
fi
