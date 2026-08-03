#!/usr/bin/env bash
# Catppuccin Mocha / Hyprland rice installer.
# Run as your NORMAL user (it sudo's where needed):
#     ./install.sh            # dotfiles + packages only
#     ./install.sh --system   # also greeter, Plymouth, vconsole, keymap, boot
#
# Idempotent. Backs up anything it would overwrite to ~/.rice-backup-<ts>/.
set -euo pipefail

BUNDLE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DO_SYSTEM=0
for a in "$@"; do
  case "$a" in
    --system) DO_SYSTEM=1 ;;
    -h|--help) sed -n '2,9p' "$0"; exit 0 ;;
    *) echo "unknown arg: $a (see --help)"; exit 1 ;;
  esac
done

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, NOT root. It will sudo when needed."; exit 1; }
command -v pacman >/dev/null || { echo "This is not an Arch system (no pacman)."; exit 1; }

ts=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.rice-backup-$ts"
say() { printf '\n\033[35m==>\033[0m %s\n' "$*"; }

# ---------------------------------------------------------------- 1. AUR helper
if ! command -v yay >/dev/null; then
  say "Installing AUR helper (yay)"
  sudo pacman -S --needed --noconfirm git base-devel
  tmp=$(mktemp -d)
  git clone https://aur.archlinux.org/yay.git "$tmp/yay"
  ( cd "$tmp/yay" && makepkg -si --noconfirm )
  rm -rf "$tmp"
fi

# ------------------------------------------------------------ 2. native packages
say "Installing native packages (pacman)"
sudo pacman -Syu --needed --noconfirm - < "$BUNDLE/packages/pacman-explicit.txt"

# --------------------------------------------------------------- 3. AUR packages
say "Installing AUR packages (yay)"
yay -S --needed --noconfirm - < "$BUNDLE/packages/aur-explicit.txt"

# --------------------------------------------------------------- 4. dotfiles
say "Installing dotfiles (backup -> $BACKUP)"
mkdir -p "$HOME/.config"
# ~/.config/*
for src in "$BUNDLE"/config/*; do
  name=$(basename "$src"); dest="$HOME/.config/$name"
  if [ -e "$dest" ]; then mkdir -p "$BACKUP/.config"; cp -a "$dest" "$BACKUP/.config/"; fi
  rm -rf "$dest"; cp -a "$src" "$HOME/.config/"
  echo "   ~/.config/$name"
done
# ~/.<dotfile>
for src in "$BUNDLE"/home/.*; do
  name=$(basename "$src"); [ "$name" = "." ] || [ "$name" = ".." ] && continue
  [ -f "$src" ] || continue
  dest="$HOME/$name"
  if [ -e "$dest" ]; then mkdir -p "$BACKUP"; cp -a "$dest" "$BACKUP/"; fi
  cp -a "$src" "$HOME/"
  echo "   ~/$name"
done

# --------------------------------------------------------------- 5. system layer
if [ "$DO_SYSTEM" -eq 1 ]; then
  say "Applying system layer (greeter, vconsole, keymap, Plymouth)"

  # console keymap + font, VT palette, greeter — copy before regenerating initramfs
  sudo install -Dm644 "$BUNDLE/system/usr/share/kbd/keymaps/ua-utf-bsdel.map" /usr/share/kbd/keymaps/ua-utf-bsdel.map
  sudo install -Dm644 "$BUNDLE/system/etc/vconsole.conf"                       /etc/vconsole.conf
  sudo install -Dm644 "$BUNDLE/system/etc/vconsole-mocha.palette"             /etc/vconsole-mocha.palette
  sudo install -Dm644 "$BUNDLE/system/etc/greetd/config.toml"                 /etc/greetd/config.toml
  sudo install -Dm644 "$BUNDLE/system/etc/systemd/system/vtcolors.service"    /etc/systemd/system/vtcolors.service

  # don't fight an existing display manager
  for dm in gdm sddm lightdm ly; do
    sudo systemctl disable "$dm.service" 2>/dev/null || true
  done
  sudo systemctl daemon-reload
  sudo systemctl enable greetd.service vtcolors.service

  # Plymouth Mocha splash + NVIDIA early-KMS + cmdline (assumes systemd-boot).
  # The script itself runs `mkinitcpio -P` at the end.
  if [ -d /boot/loader/entries ]; then
    sudo bash "$BUNDLE/system/setup-plymouth-mocha.sh"
  else
    echo "   WARN: no /boot/loader/entries — not systemd-boot."
    echo "   Skipping Plymouth/cmdline edits. Add 'quiet splash nvidia_drm.modeset=1'"
    echo "   to your bootloader manually, then re-run setup-plymouth-mocha.sh's theme part."
    sudo mkinitcpio -P
  fi
fi

say "Done."
echo "Backup of replaced files: $BACKUP (if anything existed)."
echo
echo "Next:"
echo "  - Log out / reboot. At the tuigreet greeter, pick the Hyprland session."
echo "  - First Hyprland launch: SUPER+Q terminal, SUPER+R app menu, SUPER+Space switches us/ua."
if [ "$DO_SYSTEM" -eq 1 ]; then
  echo "  - Test the splash without rebooting:"
  echo "      sudo plymouthd; sudo plymouth show-splash; sleep 4; sudo plymouth quit"
fi
