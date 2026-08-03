#!/usr/bin/env bash
# Catppuccin Mocha minimal-spinner Plymouth splash for Arch + systemd-boot + NVIDIA.
# Run with:  sudo bash ~/.config/system/setup-plymouth-mocha.sh
# Idempotent + backs up every file it edits (*.bak-plymouth). Review before running.
set -euo pipefail

BASE="#1e1e2e"      # Mocha base  -> background
MAUVE="#cba6f7"     # accent      -> spinner
THEME="catppuccin-mocha"
SRC="/usr/share/plymouth/themes/spinner"
DST="/usr/share/plymouth/themes/$THEME"
ENTRY=$(ls /boot/loader/entries/*linux.conf | head -1)
MKINIT="/etc/mkinitcpio.conf"

[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)"; exit 1; }

echo "==> 1/6 install plymouth + imagemagick"
pacman -S --needed --noconfirm plymouth imagemagick

echo "==> 2/6 build $THEME theme from the stock spinner"
[ -d "$SRC" ] || { echo "spinner theme missing at $SRC"; exit 1; }
rm -rf "$DST"; cp -r "$SRC" "$DST"
rm -f "$DST/watermark.png"          # minimal: no distro logo

cat > "$DST/$THEME.plymouth" <<EOF
[Plymouth Theme]
Name=Catppuccin Mocha
Description=Minimal Mocha spinner
ModuleName=two-step

[two-step]
ImageDir=$DST
HorizontalAlignment=.5
VerticalAlignment=.5
Transition=none
TransitionDuration=0.0
BackgroundStartColor=0x${BASE#\#}
BackgroundEndColor=0x${BASE#\#}
DialogHorizontalAlignment=.5
DialogVerticalAlignment=.382
EOF

echo "==> 3/6 recolor spinner frames to mauve (luminance-preserving)"
shopt -s nullglob
for png in "$DST"/throbber-*.png "$DST"/progress-*.png "$DST"/animation-*.png; do
  magick "$png" -channel RGB +level-colors "black,$MAUVE" "$png"
done
shopt -u nullglob

# install.sh exports HAS_NVIDIA from its preflight; standalone runs re-detect.
if [ -z "${HAS_NVIDIA:-}" ]; then
  HAS_NVIDIA=0
  command -v lspci >/dev/null && lspci | grep -i 'vga\|3d controller' | grep -qi nvidia && HAS_NVIDIA=1
fi

echo "==> 4/6 mkinitcpio: early-KMS modules + plymouth hook"
cp -n "$MKINIT" "$MKINIT.bak-plymouth"
# GPU modules in initramfs (only if MODULES is still empty)
if [ "$HAS_NVIDIA" -eq 1 ]; then
  sed -i -E 's/^MODULES=\(\)/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' "$MKINIT"
else
  echo "   no NVIDIA GPU — leaving MODULES alone (amdgpu/i915 load fine without early KMS)"
fi
# plymouth hook right after udev (only if not present yet)
sed -i -E '/^HOOKS=/{ /plymouth/! s/\budev\b/udev plymouth/ }' "$MKINIT"
echo "   MODULES -> $(grep '^MODULES' "$MKINIT")"
echo "   HOOKS   -> $(grep '^HOOKS'   "$MKINIT")"

echo "==> 5/6 kernel cmdline: quiet splash"
cp -n "$ENTRY" "$ENTRY.bak-plymouth"
CMDLINE_FLAGS=(quiet splash loglevel=3 rd.udev.log_level=3 vt.global_cursor_default=0)
[ "$HAS_NVIDIA" -eq 1 ] && CMDLINE_FLAGS+=(nvidia_drm.modeset=1)
for flag in "${CMDLINE_FLAGS[@]}"; do
  grep -qE "^options .*(^| )${flag//./\\.}( |\$)" "$ENTRY" || sed -i "/^options/ s/\$/ $flag/" "$ENTRY"
done
echo "   $(grep '^options' "$ENTRY")"

echo "==> 6/6 set default theme + regenerate initramfs"
plymouth-set-default-theme -R "$THEME"

echo
echo "DONE. Reboot to see it.  Test now without rebooting:"
echo "    sudo plymouthd ; sudo plymouth show-splash ; sleep 4 ; sudo plymouth quit"
echo
echo "ROLLBACK if boot misbehaves: at the systemd-boot menu press 'e', remove"
echo "'splash' (and 'quiet') from the line, boot, then restore the .bak-plymouth files"
echo "and run 'mkinitcpio -P'."
