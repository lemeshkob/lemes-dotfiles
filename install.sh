#!/usr/bin/env bash
# Catppuccin Mocha / Hyprland rice installer.
# Run as your NORMAL user (it sudo's where needed):
#     ./install.sh              # rice packages + dotfiles
#     ./install.sh --extras     # also my personal apps (steam, browsers, ...)
#     ./install.sh --system     # also greeter, Plymouth, vconsole, keymap, boot
#     ./install.sh --check      # preflight only: report what this machine needs, change nothing
#
# Idempotent. Backs up anything it would overwrite to ~/.rice-backup-<ts>/.
set -euo pipefail

BUNDLE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DO_SYSTEM=0
DO_EXTRAS=0
DO_CHECK=0
for a in "$@"; do
  case "$a" in
    --system) DO_SYSTEM=1 ;;
    --extras) DO_EXTRAS=1 ;;
    --check)  DO_CHECK=1 ;;
    -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
    *) echo "unknown arg: $a (see --help)"; exit 1 ;;
  esac
done

[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, NOT root. It will sudo when needed."; exit 1; }
command -v pacman >/dev/null || { echo "This is not an Arch system (no pacman)."; exit 1; }

ts=$(date +%Y%m%d-%H%M%S)
BACKUP="$HOME/.rice-backup-$ts"
say()  { printf '\n\033[35m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m    ! %s\033[0m\n' "$*"; }
ok()   { printf '\033[32m    ok\033[0m %s\n' "$*"; }

# ============================================================ 0. preflight
# The rice was built on: AMD CPU, NVIDIA GPU, systemd-boot, HiDPI console.
# Detect where this machine differs and adapt the package list instead of
# blindly installing the wrong microcode / GPU driver.

say "Preflight — checking this machine against the rice's assumptions"

# --- CPU microcode
case "$(grep -m1 '^vendor_id' /proc/cpuinfo | awk '{print $3}')" in
  GenuineIntel) UCODE=intel-ucode ;;
  AuthenticAMD) UCODE=amd-ucode ;;
  *)            UCODE="" ;;
esac
if [ -n "$UCODE" ]; then ok "CPU microcode: $UCODE"
else warn "Unknown CPU vendor — no microcode package will be installed."; fi

# --- GPU
HAS_NVIDIA=0
if command -v lspci >/dev/null; then
  GPU=$(lspci | grep -i 'vga\|3d controller' | sed 's/.*: //' | head -1)
  if lspci | grep -i 'vga\|3d controller' | grep -qi nvidia; then HAS_NVIDIA=1; fi
  [ -n "$GPU" ] || GPU="(none detected)"
else
  GPU="(lspci unavailable — assuming no NVIDIA)"
fi
if [ "$HAS_NVIDIA" -eq 1 ]; then
  ok "GPU: $GPU — NVIDIA driver + early KMS will be used"
else
  warn "GPU: $GPU"
  warn "Not NVIDIA — skipping nvidia-open-dkms/libva-nvidia-driver and the"
  warn "nvidia_drm.modeset=1 cmdline. Review the NVIDIA env vars in"
  warn "config/hypr/hyprland.lua; they are harmless but pointless off NVIDIA."
fi

# --- bootloader (only matters for --system)
BOOTLOADER=other
if   [ -d /boot/loader/entries ]; then BOOTLOADER=systemd-boot; ok "Bootloader: systemd-boot"
elif [ -d /boot/grub ];           then BOOTLOADER=grub;        warn "Bootloader: GRUB — the Plymouth/cmdline step will be skipped."
else                                                           warn "Bootloader: not detected — the Plymouth/cmdline step will be skipped."
fi

# --- build the effective package list
PKGS=$(mktemp); AURPKGS=$(mktemp)
trap 'rm -f "$PKGS" "$AURPKGS"' EXIT
cat "$BUNDLE/packages/rice.txt"     > "$PKGS"
cat "$BUNDLE/packages/aur-rice.txt" > "$AURPKGS"
if [ "$DO_EXTRAS" -eq 1 ]; then
  cat "$BUNDLE/packages/extras.txt"     >> "$PKGS"
  cat "$BUNDLE/packages/aur-extras.txt" >> "$AURPKGS"
fi
# swap microcode for this CPU
sed -i '/^amd-ucode$/d;/^intel-ucode$/d' "$PKGS"
[ -n "$UCODE" ] && echo "$UCODE" >> "$PKGS"
# drop NVIDIA bits on non-NVIDIA hardware
if [ "$HAS_NVIDIA" -eq 0 ]; then
  sed -i '/^nvidia-open-dkms$/d;/^libva-nvidia-driver$/d' "$PKGS"
fi
sort -u -o "$PKGS" "$PKGS"
sort -u -o "$AURPKGS" "$AURPKGS"
ok "$(wc -l < "$PKGS") native + $(wc -l < "$AURPKGS") AUR packages to install"

if [ "$DO_CHECK" -eq 1 ]; then
  say "Check only — nothing was changed."
  echo "Native packages:"; sed 's/^/    /' "$PKGS"
  echo "AUR packages:";    sed 's/^/    /' "$AURPKGS"
  exit 0
fi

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
sudo pacman -Syu --needed --noconfirm - < "$PKGS"

# --------------------------------------------------------------- 3. AUR packages
say "Installing AUR packages (yay)"
yay -S --needed --noconfirm - < "$AURPKGS"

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
  [ -f "$src" ] || continue          # also skips . and ..
  name=$(basename "$src"); dest="$HOME/$name"
  if [ -e "$dest" ]; then mkdir -p "$BACKUP"; cp -a "$dest" "$BACKUP/"; fi
  cp -a "$src" "$HOME/"
  echo "   ~/$name"
done

# ----------------------------------------------------------------- 5. zsh
# .zshrc sources oh-my-zsh and calls zoxide — oh-my-zsh is not a package, so
# without this every new shell throws. And installing zsh doesn't make it the
# login shell.
say "Setting up zsh"
if [ ! -d "$HOME/.oh-my-zsh" ]; then
  echo "   fetching oh-my-zsh"
  RUNZSH=no CHSH=no KEEP_ZSHRC=yes \
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
else
  echo "   ~/.oh-my-zsh already present"
fi
ZSH_BIN=$(command -v zsh || true)
if [ -z "$ZSH_BIN" ]; then
  warn "zsh not found — skipping login-shell change"
elif [ "$(getent passwd "$USER" | cut -d: -f7)" != "$ZSH_BIN" ]; then
  echo "   setting login shell to $ZSH_BIN (may prompt for your password)"
  chsh -s "$ZSH_BIN" || warn "chsh failed — run it yourself: chsh -s $ZSH_BIN"
else
  echo "   login shell is already $ZSH_BIN"
fi

# --------------------------------------------------------------- 6. system layer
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

  # Plymouth Mocha splash + NVIDIA early-KMS + cmdline (systemd-boot only).
  # The script itself runs `mkinitcpio -P` at the end.
  if [ "$BOOTLOADER" = systemd-boot ]; then
    sudo HAS_NVIDIA="$HAS_NVIDIA" bash "$BUNDLE/system/setup-plymouth-mocha.sh"
  else
    warn "Bootloader is not systemd-boot — skipping Plymouth/cmdline edits."
    warn "Add 'quiet splash loglevel=3' (plus 'nvidia_drm.modeset=1' on NVIDIA)"
    warn "to your bootloader's kernel cmdline manually."
    sudo mkinitcpio -P
  fi
fi

say "Done."
echo "Backup of replaced files: $BACKUP (if anything existed)."
echo
echo "Next:"
echo "  - Log out / reboot. At the tuigreet greeter, pick the Hyprland session."
echo "  - First Hyprland launch: SUPER+Q terminal, SUPER+R app menu, SUPER+Space switches us/ua."
[ "$DO_EXTRAS" -eq 1 ] || echo "  - Personal apps were NOT installed. Add them with: ./install.sh --extras"
if [ "$DO_SYSTEM" -eq 1 ]; then
  echo "  - Test the splash without rebooting:"
  echo "      sudo plymouthd; sudo plymouth show-splash; sleep 4; sudo plymouth quit"
fi
