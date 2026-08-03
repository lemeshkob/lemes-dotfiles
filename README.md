# lemes-dotfiles — Catppuccin Mocha / Hyprland

My Arch + Hyprland (Wayland, NVIDIA) Catppuccin Mocha setup: dotfiles, the full
package set, and an optional system layer (tuigreet greeter, Plymouth Mocha
splash, console font + keymap, early-KMS).

Accent: **mauve** `#cba6f7`. Font: JetBrainsMono Nerd Font.

## Install

```sh
git clone git@github.com:lemeshkob/lemes-dotfiles.git
cd lemes-dotfiles
./install.sh --check    # report what this machine needs, change nothing
./install.sh            # rice packages + dotfiles + zsh
./install.sh --extras   # + my personal apps (steam, browsers, editors, …)
./install.sh --system   # + greeter, Plymouth, vconsole/keymap, boot cmdline
```

Flags combine. Run as your **normal user** (it `sudo`s where needed). Anything
it would overwrite is backed up to `~/.rice-backup-<timestamp>/`. Re-runnable.

**Start with `--check`.** It runs the preflight alone: detects your CPU vendor,
GPU vendor and bootloader, prints the exact package list it would install, and
exits without touching anything.

What a real run does, in order: preflight → bootstraps `yay` → installs native
packages → installs AUR packages → copies dotfiles → installs oh-my-zsh and sets
zsh as your login shell → (with `--system`) installs the system files, disables
other display managers, enables `greetd`+`vtcolors`, and runs the Plymouth setup
(which adds early-KMS modules, the `splash` cmdline, and regenerates the
initramfs).

The preflight adapts the install to your hardware rather than assuming mine: it
swaps `amd-ucode` ↔ `intel-ucode` for your CPU, drops `nvidia-open-dkms` /
`libva-nvidia-driver` and the `nvidia_drm.modeset=1` cmdline on non-NVIDIA GPUs,
and skips the Plymouth boot-entry edit if you're not on systemd-boot.

## What's inside

| Path | Goes to | Notes |
|------|---------|-------|
| `config/` | `~/.config/` | hypr, waybar (+scripts), rofi, kitty, dunst, gtk-3.0, qt5/6ct, yazi, spotify-player, gsimplecal, neofetch, `mimeapps.list`. Wallpaper is `config/hypr/wallpaper.png`. |
| `home/` | `~/` | `.zshrc`, `.zshenv`, `.profile`, `.bashrc` |
| `packages/rice.txt` | — | native packages the rice needs (`pacman -S`) |
| `packages/extras.txt` | — | my personal apps — only with `--extras` |
| `packages/aur-rice.txt` | — | AUR packages the rice needs (`yay -S`) |
| `packages/aur-extras.txt` | — | personal AUR apps — only with `--extras` |
| `system/` | `/` | greetd config, `vconsole.conf`, VT palette, `vtcolors.service`, the `ua-utf-bsdel` keymap, and `setup-plymouth-mocha.sh` |

btop is installed but ships **no config here** — mine is stock (`~/.config/btop`
holds only an empty `themes/`), so it runs with btop's own default theme rather
than Mocha.

Hyprland is configured in **Lua** (`config/hypr/hyprland.lua`) — requires
Hyprland 0.55+. Older versions expect `hyprland.conf` and will ignore this file.

## Keybinds (the ones you need on first login)

| Key | Action |
|-----|--------|
| `SUPER+Q` | terminal (kitty) |
| `SUPER+R` | app menu (rofi) |
| `SUPER+Space` | switch keyboard layout (us ↔ ua) |

## Read before `--system` — machine-specific assumptions

These are baked to match my machine. Adjust on the target if it differs:

- **Bootloader = systemd-boot.** The Plymouth step edits a
  `/boot/loader/entries/*linux.conf` entry (adds `quiet splash loglevel=3
  nvidia_drm.modeset=1 …`). On GRUB/rEFInd the installer skips that step and
  tells you to add the flags yourself.
- **GPU = NVIDIA.** `nvidia-open-dkms` + `nvidia-utils` are in the package list,
  the early-KMS `MODULES=(nvidia …)` are added to mkinitcpio, and Hyprland sets
  NVIDIA env vars. On AMD/Intel: remove the nvidia packages, skip the MODULES
  edit, and drop the `nvidia_drm.modeset=1` flag.
- **Microcode.** The native list contains whichever of `intel-ucode` /
  `amd-ucode` this machine uses — swap it for the target CPU vendor.
- **Console font `latarcyrheb-sun32`** is sized for a HiDPI (1440p+) console.
  On a smaller panel it'll look large — change `FONT=` in
  `system/etc/vconsole.conf` (e.g. `default8x16`) before installing.
- **Keyboard layout `us,ua`** with `grp:win_space_toggle` (SUPER+Space), and the
  console `KEYMAP=ua-utf-bsdel` (Ukrainian + Backspace=DEL fix). If you don't
  want Ukrainian, set `kb_layout`/`kb_options` in `config/hypr/hyprland.lua` and
  `KEYMAP=` in `system/etc/vconsole.conf`.
- **Greeter.** The `greeter` user is created by the `greetd` package. tuigreet
  launches Hyprland via `start-hyprland` (Arch `hyprland` package). The package
  list also pins `linux`/headers — fine to keep on Arch.

## Secrets

Nothing here contains credentials. Two notes:

- `config/spotify-player/app.toml` has its `client_id` commented out — register
  your own Spotify app if you want one, otherwise spotify-player uses its
  built-in default.
- `home/.zshrc` / `.bashrc` are published verbatim. If you fork this and add
  tokens to them, they'll go up with your next commit.

## Rollback (system layer)

`setup-plymouth-mocha.sh` writes `*.bak-plymouth` next to every file it edits
(`/etc/mkinitcpio.conf`, the boot entry). To undo: restore those, run
`sudo mkinitcpio -P`, then `sudo systemctl disable greetd vtcolors`. If boot
hangs, at the systemd-boot menu press `e` and delete `splash` (and `quiet`).
