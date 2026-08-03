# lemes-dotfiles — Catppuccin Mocha / Hyprland

My Arch + Hyprland (Wayland, NVIDIA) Catppuccin Mocha setup: dotfiles, the full
package set, and an optional system layer (tuigreet greeter, Plymouth Mocha
splash, console font + keymap, early-KMS).

Accent: **mauve** `#cba6f7`. Font: JetBrainsMono Nerd Font.

## Install

```sh
git clone git@github.com:lemeshkob/lemes-dotfiles.git
cd lemes-dotfiles
./install.sh            # dotfiles + packages
./install.sh --system   # + greeter, Plymouth, vconsole/keymap, boot cmdline
```

Run as your **normal user** (it `sudo`s where needed). Anything it would
overwrite is backed up to `~/.rice-backup-<timestamp>/`. Re-runnable.

What it does, in order: bootstraps `yay` → installs native packages → installs
AUR packages → copies dotfiles → (with `--system`) installs the system files,
disables other display managers, enables `greetd`+`vtcolors`, and runs the
Plymouth setup (which also adds NVIDIA early-KMS modules, the `splash` cmdline,
and regenerates the initramfs).

## What's inside

| Path | Goes to | Notes |
|------|---------|-------|
| `config/` | `~/.config/` | hypr, waybar (+scripts), rofi, kitty, dunst, btop, gtk-3.0, qt5/6ct, yazi, spotify-player, gsimplecal, neofetch, `mimeapps.list`. Wallpaper is `config/hypr/wallpaper.png`. |
| `home/` | `~/` | `.zshrc`, `.zshenv`, `.profile`, `.bashrc` |
| `packages/pacman-explicit.txt` | — | native explicit packages (`pacman -S`) |
| `packages/aur-explicit.txt` | — | AUR packages (`yay -S`) |
| `system/` | `/` | greetd config, `vconsole.conf`, VT palette, `vtcolors.service`, the `ua-utf-bsdel` keymap, and `setup-plymouth-mocha.sh` |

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
