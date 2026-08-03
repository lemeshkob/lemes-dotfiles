#!/usr/bin/env bash
# Now-playing for waybar via playerctl (MPRIS). Streams updates with -F.
command -v playerctl >/dev/null 2>&1 || exit 0

playerctl -a metadata --format \
  '{"text": "{{markup_escape(artist)}} - {{markup_escape(title)}}", "tooltip": "{{playerName}}: {{markup_escape(title)}}", "alt": "{{status}}", "class": "{{lc(status)}}"}' \
  -F 2>/dev/null
