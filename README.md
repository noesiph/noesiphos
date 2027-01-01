# NoesiphOS

My Arch Linux desktop. Hyprland with a Lua config, and a shell made with Quickshell.

Black and grey with orange accents, square corners, and a dark and a white mode.

![Desktop](screenshots/desktop.png)

| | |
|---|---|
| ![Main panel](screenshots/panel.png) | ![Main panel, white mode](screenshots/panel-white.png) |
| ![Window overview](screenshots/overview.png) | ![White mode](screenshots/white.png) |

![Window info](screenshots/dossier.png)

## Features

| Feature | Shortcut |
|---|---|
| Main panel with launcher, mixer, notifications, music and system tiles | `SUPER + Space` |
| Clipboard history | `SUPER + V` |
| Window overview | `SUPER + Tab` |
| Emoji and sticker picker | `SUPER + .` |
| Quick notes | `SUPER + N` |
| Settings app | `SUPER + ,` |
| Shortcut list | hold `SUPER + /` |
| White / dark mode | `SUPER + SHIFT + T` |
| Main window with a scrolling column | `SUPER + P` |
| Volume of a single app | `SUPER + SHIFT + scroll` |
| Window info | hold `SUPER + I` |
| Screenshot with a caption | `SUPER + middle drag` |
| Screen recorder | `SUPER + O` |
| Synced lyrics | `SUPER + Y` |
| Countdown timer | `SUPER + SHIFT + N` |
| Side terminal | `` SUPER + ` `` |
| Control the mouse with the keyboard | `SUPER + K` |
| File shelf | `SUPER + H`, or drag files to the top right corner |

Also included:

- Animated workspace squares
- Volume, battery and song lines around the screen
- Touchpad gestures for workspaces, volume and overview
- Lock screen, SDDM and GRUB themes
- Spotify Story, a portrait music visualizer
- yyoutube, a terminal interface for yt-dlp
- mpv player bar
- LibreWolf theme for use with Sidebery
- Frame cursor theme

All shortcuts are in [HOTKEYS.md](HOTKEYS.md).

## Install

Download the files:

```
git clone https://github.com/noesiph/noesiphos
cd noesiphos
```

Back up your own configs:

```
mkdir -p ~/.config ~/.local
cp -r ~/.config ~/.config.bak
```

Install the packages:

```
sudo pacman -S --needed - < packages.txt
yay -S --needed - < aur.txt
```

The second command needs [yay](https://github.com/Jguer/yay). Optional: `easyeffects` adds sound effects to the mixer, `noto-fonts-cjk` adds Chinese, Japanese and Korean text.

Copy the files:

```
cp -r home/.config/* ~/.config/
cp -r home/.local/* ~/.local/
fc-cache -f
```

Turn on the login screen, network and Bluetooth, if your system does not use them yet:

```
sudo systemctl enable NetworkManager bluetooth sddm
```

Restart and choose Hyprland on the login screen.

### Optional

Send files from the file shelf to your phone or another computer. The other device needs the [LocalSend](https://localsend.org) app, on the same network.

```
yay -S localsend-cli-bin
```

Use fish as your shell. It asks for the `sudo` password in the panel.

```
chsh -s /usr/bin/fish
```

Login screen theme. To undo it, change `Current=` in `/etc/sddm.conf`.

```
sudo sh ~/.config/sddm-theme/noesiph/install.sh
```

GRUB theme. It only changes the look, not the boot entries. To undo it, restore `/etc/default/grub.bak-noesiph` and run `grub-mkconfig -o /boot/grub/grub.cfg`.

```
sudo sh ~/.config/grub-theme/noesiph/install.sh
```

LibreWolf theme. Copy `browser/librewolf/chrome` and `user.js` into your profile folder, which is listed in `about:profiles`. Paste `sidebery.css` into the Sidebery style editor.

## Update

Run this in the `noesiphos` folder:

```
./update.sh
```

- Files you did not change are replaced.
- Files you changed get the new parts and keep your changes.
- If you changed the same lines, your file stays and the new version is saved next to it, ending in `.new`.
- Everything that is replaced is backed up in `~/.local/share/noesiphos-backup`.

`./update.sh --check` shows what would change. New packages are listed, not installed.

Keep the `noesiphos` folder and do not edit the files inside it. To hear about new versions, choose Watch, Custom, Releases on GitHub.

## Files

| Folder | Contents |
|---|---|
| `home/.config/hypr` | Hyprland and hypridle |
| `home/.config/quickshell` | Shell |
| `home/.config` | kitty, yazi, fish, neovim, cava, btop, mpv, zathura, swayimg, kew, GTK |
| `home/.config/sddm-theme` | Login screen theme |
| `home/.config/grub-theme` | Boot menu theme |
| `home/.local/bin` | Scripts |
| `home/.local/share` | Fonts and cursor theme |
| `browser/librewolf` | Browser theme |

## Things to change

| What | Where |
|---|---|
| Monitor | `MONITORS` in `~/.config/hypr/hyprland.lua` |
| Default apps | `DEFAULT APPS` in the same file |
| Keyboard layout | `KEYBOARD, MOUSE AND TOUCHPAD` in the same file |
| Gaps, blur, sounds and other options | `SUPER + ,` |
| Lock screen wallpaper | `wallpaper` in `~/.config/quickshell/LockScreen.qml` |
| Notes folder | `QS_VAULT` environment variable, default `~/notes` |
| Text recognition language | `lang=` in `~/.config/quickshell/ocr.sh` |
| Currencies | `ShowOff.qml` and `ShowOffView.qml` in `~/.config/quickshell` |

For previews on the mpv time line, add [thumbfast](https://github.com/po5/thumbfast) to `~/.config/mpv/scripts`.

## Screen sizes

The desktop, login screen and boot menu adjust to the screen. I use it at 1920x1080. In a virtual machine it was also tested at 1280x800, 1366x768, 4K and upright.

With two screens, the panel opens on the screen you are using. The workspace squares, the desktop number and the side lines stay on one screen.

Hyprland chooses the display scale. If everything is too small or too large, set `scale` under `MONITORS` in `~/.config/hypr/hyprland.lua`, for example `scale = "1.5"`.

The Spotify Story window needs a screen at least 1080 pixels high. The boot menu uses 1920x1080 on screens above 1600 lines.

## Bugs

[Open an issue](https://github.com/noesiph/noesiphos/issues/new/choose). Remove private information from logs and screenshots first.

## Credits

- [DotMatrix](https://github.com/Gissio/font_DotMatrix) font by Gissio
- Share Tech Mono and IBM Plex fonts
- [Hyprland](https://github.com/hyprwm/Hyprland) and [Quickshell](https://quickshell.org)
- [gruvbox](https://github.com/morhetz/gruvbox) for the accent colours

## License

MIT. The [fonts](licenses/FONTS.md) and third-party plugins keep their own licenses.
