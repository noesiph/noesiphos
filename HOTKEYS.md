# Shortcuts

Hold `SUPER + /` to see the shortcuts on screen. SUPER is the Windows key.

- [Apps](#apps)
- [Windows](#windows)
- [Workspaces](#workspaces)
- [Panel and popups](#panel-and-popups)
- [System](#system)
- [Screenshots and recording](#screenshots-and-recording)
- [Sound, brightness and music](#sound-brightness-and-music)
- [Main panel](#main-panel)
- [Window overview](#window-overview)
- [Other popups](#other-popups)
- [Mouse mode](#mouse-mode)
- [Files (yazi)](#files-yazi)
- [Spotify Story](#spotify-story)
- [Browser](#browser)
- [Video player (mpv)](#video-player-mpv)
- [File shelf](#file-shelf)
- [Problems](#problems)

## Apps

| Keys | Action |
|---|---|
| SUPER + Enter | Terminal |
| SUPER + B | Browser |
| SUPER + E | Files |
| SUPER + R | App launcher |
| SUPER + ` | Side terminal |
| SUPER + X | Menu key (right-click menu) |
| SUPER + , | Settings |

## Windows

| Keys | Action |
|---|---|
| SUPER + Q | Close |
| SUPER + F | Fullscreen |
| SUPER (hold, in fullscreen) | Show the workspace squares |
| SUPER + T | Float or tile |
| SUPER + SHIFT + P | Pin on every workspace |
| SUPER + J | Flip the split |
| SUPER + arrows | Move focus |
| SUPER + ALT + arrows | Move the window in the layout |
| SUPER + SHIFT + arrows | Resize |
| SUPER + CTRL + arrows | Move a floating window |
| SUPER + left drag | Move |
| SUPER + right drag | Resize |
| SUPER + I (hold) | Window info |
| SUPER + SHIFT + scroll | Volume of the active app |

Browsers and Electron apps are resized when you release the button.

### Main window with a scrolling column

| Keys | Action |
|---|---|
| SUPER + P | On or off for this workspace |
| SUPER + Left | Focus the main window |
| SUPER + Right | Focus the column |
| SUPER + Up / Down | Previous or next window in the column |
| SUPER + scroll | Scroll the column |

## Workspaces

| Keys | Action |
|---|---|
| SUPER + 1 to 0 | Go to workspace 1 to 10 |
| SUPER + SHIFT + 1 to 0 | Send the window to workspace 1 to 10 |
| SUPER + A / S / D | Show or hide a scratchpad |
| SUPER + SHIFT + A / S / D | Send the window to a scratchpad |
| 3 fingers left / right | Previous or next workspace |
| 4 fingers up / down | Window overview |

## Panel and popups

| Keys | Action |
|---|---|
| SUPER + Space | Main panel |
| SUPER + V | Clipboard history |
| SUPER + N | Quick note |
| SUPER + H | File shelf |
| SUPER + . | Emoji and stickers |
| SUPER + / (hold) | Shortcut list |
| SUPER + Y | Lyrics of the current Spotify song |

To show Japanese lyrics in romaji, run `~/.config/quickshell/romaji.py --setup` once.

## System

| Keys | Action |
|---|---|
| SUPER + L | Lock |
| SUPER + M | Log out |
| SUPER + G | Gaming mode (no blur) |
| SUPER + SHIFT + T | White or dark mode |
| SUPER + SHIFT + N | Countdown timer |
| SUPER + K | Mouse mode |
| SUPER + ALT + scroll | Zoom |

## Screenshots and recording

| Keys | Action |
|---|---|
| Print | Copy the screen |
| SUPER + Print | Save the screen to `~/Pictures/Screenshots` |
| ALT + Print | Copy an area |
| CTRL + Print | Copy the active window |
| SUPER + ALT + Print | Copy text from an area |
| SUPER + middle drag | Screenshot with a caption |
| SUPER + O | Record the screen with computer sound |
| SUPER + SHIFT + O | Record the screen with the microphone |
| SUPER + ALT + O | Record the active window |

Press the same recording shortcut again to stop.

## Sound, brightness and music

| Keys | Action |
|---|---|
| Volume keys | Volume |
| Mic mute key | Mute the microphone |
| Brightness keys | Screen brightness |
| Media keys | Play, pause, next, previous |
| SUPER + SHIFT + Page Down / Page Up | Next or previous song |
| 3 fingers up / down | Volume |
| Scroll on the song line | Seek 5 seconds |

## Main panel

Open it with `SUPER + Space`. Use the arrow keys or WASD to open a side, and the opposite arrow or Esc to go back. Q closes the panel.

### Clock

| Keys | Action |
|---|---|
| Left | Mixer |
| Right | Notifications |
| Up | Music |
| Down | System tiles |
| Space | Show or hide all four sides |
| Enter | Show-off screen |
| Any letter | App launcher |
| `>` and a name | Run a script, for example `>picker` |
| A sum, for example `12*3` | Calculator |
| Ctrl + V | Clipboard |
| Ctrl + N | Quick note |
| Ctrl + R | Recorder |
| Ctrl + I | System information |
| Ctrl + S | Internet speed test |

### Show-off screen

| Keys | Action |
|---|---|
| W | Add a glass of water |
| Shift + W | Undo |
| Shift + R | Reset the widget positions |
| Esc | Close |

### App launcher

| Keys | Action |
|---|---|
| Up / Down, Tab, Ctrl + J / K | Select |
| Page Up / Page Down, Home / End | Jump |
| Enter | Open |
| Ctrl + U | Clear the search |
| Esc | Close |

### Music

| Keys | Action |
|---|---|
| Left / Right | Seek 5 seconds |
| Shift + Left / Right | Previous or next song |
| Enter or Space | Play or pause |
| Up | Background apps |

### Mixer

| Keys | Action |
|---|---|
| Left / Right | Select |
| Up / Down | Change the level |
| Enter or Space | Mute, or press the button |
| Tab | Switch the output device |
| P | Advanced mixer |

### Notifications

| Keys | Action |
|---|---|
| Up / Down | Select |
| Enter | Open the group, or dismiss a single notification |
| Delete | Clear the selected app |
| Shift + Delete | Clear all |

### System tiles

Enter is the main action. Space or right-click is the second action.

| Tile | Enter | Space | Number keys |
|---|---|---|---|
| Wi-Fi | Networks | On or off | |
| Bluetooth | Devices | On or off | |
| Mic | Mute | Switch the microphone | |
| DND | Do not disturb | | |
| Caffeine | Keep the screen on | | 1: 5 min, 2: 15 min, 3: 6 h, 4: no limit |
| Power | Lock, suspend, log out, reboot, shut down | | |
| Night | Night light | Next warmth | 1 to 3: warmth |
| Game | Gaming mode | | |
| Mono | Greyscale | | |
| Picker | Copy a colour from the screen | | |
| Light | White or dark mode | | |
| Energy | Next power mode | Previous power mode | 1: saver, 2: balanced, 3: performance |

In the Wi-Fi and Bluetooth lists, Tab scans again. Backspace forgets a Bluetooth device.

### Clipboard

| Keys | Action |
|---|---|
| Type | Search |
| Up / Down | Select |
| Left / Right, or Alt + 1 to 7 | Category |
| Enter | Copy |
| Delete | Remove |
| Ctrl + P | Pin |
| Ctrl + E | Clear everything except pinned entries |

### Recorder

| Keys | Action |
|---|---|
| Up / Down | Select a setting |
| Left / Right, or 1 to 3 | Change it |
| Enter | Start or stop |

### Quick note

| Keys | Action |
|---|---|
| Ctrl + Enter | Save |
| Esc | Close and keep the draft |
| Alt + 1 / Alt + 2 | New note or daily note |
| Tab / Shift + Tab | Indent or outdent |
| Ctrl + B / Ctrl + I | Bold or italic |

## Window overview

Open it with `SUPER + Tab`.

| Keys | Action |
|---|---|
| Tab / Shift + Tab | Next or previous window |
| Type | Filter |
| Arrows | Select a workspace |
| Shift + arrows | Move the window to another workspace |
| 1 to 0 | Go to a workspace |
| Enter | Open |
| Delete | Close the window |

## Other popups

### Countdown timer

| Keys | Action |
|---|---|
| Numbers | Set the time: `25` is 25 minutes, `1:30` is 1 minute 30 seconds |
| Up / Down | 1 minute, with Shift 5 minutes |
| Left / Right | 10 seconds |
| Enter or Space | Start or pause |
| R | Reset |
| SUPER + SHIFT + N | Stop the alarm |

### Emoji

| Keys | Action |
|---|---|
| Type | Search |
| Tab / Shift + Tab | Category |
| Enter or click | Insert |
| Shift + Left / Right | Skin tone |
| Ctrl + P or right-click | Add to favourites |

### Stickers

| Keys | Action |
|---|---|
| Enter or click | Send |
| Drag | Drop it in a chat |
| Ctrl + C / Ctrl + V | Copy or add |
| Ctrl + E or right-click | Edit |
| F2 | Keywords |
| Delete twice | Move to the bin |

In the editor, Ctrl + Enter saves and sends, Ctrl + S saves as a new sticker and Ctrl + Z undoes a brush stroke. The sticker folder can be changed in the settings.

### Settings

| Keys | Action |
|---|---|
| Up / Down | Select |
| Left / Right | Change |
| Enter or Space | On or off |
| Tab / Shift + Tab | Section |
| R | Reset the row |

## Mouse mode

Start it with `SUPER + K`.

| Keys | Action |
|---|---|
| H J K L or arrows | Move, faster with Shift, slower with Ctrl |
| Space | Left click |
| Enter | Right click |
| M | Middle click |
| U / D | Scroll |
| Esc | Exit |

## Files (yazi)

Press F1 in yazi for the full list.

| Keys | Action |
|---|---|
| H J K L | Move |
| Space | Select |
| Y / X / P | Copy, cut, paste |
| D / Shift + D | Move to the bin, delete |
| A / R | New file, rename |
| Shift + C | Compress |
| F or / | Filter, find |
| S | Search |
| T | New tab |
| C Y | Copy the file for other apps |
| C C | Copy the path |
| C S | Size and free space |
| G V | Picture gallery |
| G S / G R | Screenshots, recordings |
| G U | USB drives |
| Q | Quit |

## Spotify Story

| Keys | Action |
|---|---|
| Left / Right | Seek 2 seconds |
| Double-click the slider | Set the start or end mark |
| Shift + Left / Right | Move the last mark |
| Delete | Remove the last mark |
| Space | Play from the start mark |
| R | Record |
| S | Settings |
| B | Beat |
| Q | Close |

Recordings are saved in `~/Videos/Recordings`.

## Browser

These need the Sidebery and Vimium C add-ons.

| Keys | Action |
|---|---|
| Ctrl + L | Address bar |
| Ctrl + T / Ctrl + W | New tab, close tab |
| Alt + . / Alt + , | Next or previous Sidebery panel |
| Alt + Shift + 1 to 4 | Go to a Sidebery panel |
| Alt + Shift + E | New child tab |
| Alt + Page Up / Page Down | Move the tab |

Vimium C uses its default keys, except J for the next tab and K for the previous tab.

## Video player (mpv)

| Keys | Action |
|---|---|
| Space | Pause |
| Left / Right | 5 seconds |
| Up / Down | 1 minute |
| Scroll, 9 / 0 | Volume |
| M | Mute |
| F | Fullscreen |
| J | Next subtitles |
| [ / ] | Speed |
| B | Keep the bar visible |
| Right-click | Menu |

## File shelf

| Action | Result |
|---|---|
| Drag files to the top right corner | Store them |
| Drag from the shelf | Drop all stored files |
| Hold SUPER while dropping | Keep them on the shelf |
| Middle-click | Send them with LocalSend |
| Hold the middle button | Choose the device |
| Right-click | Empty it, or stop sending |

The original files are not moved. Sending needs `localsend-cli-bin`, see Optional in the README.

### With the keyboard

Copy files in yazi with C Y, then press SUPER + H. An empty shelf takes them right away.

| Keys | Action |
|---|---|
| SUPER + H | Open or close |
| Enter | Send |
| D | Choose the device |
| V | Add copied files or a screenshot |
| C | Copy all stored files |
| X | Empty it |
| Esc | Close |

## Problems

| Problem | Solution |
|---|---|
| Hyprland started in safe mode | Press SUPER + Q and run `rice-rescue` |
| Update a package held by rice-rescue | Run `rice-rescue release` |
| The keyboard does not type | Press Esc to leave mouse mode |
