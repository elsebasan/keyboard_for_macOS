# HyperX Alloy FPS Pro on macOS

Makes the **FN layer** of the HyperX Alloy FPS Pro (HX-KB4BL1-US, USB `0951:16D2`) work on macOS. It also swaps Alt and Win so the layout matches a Mac keyboard.

| Keys | Function |
|---|---|
| FN + F6 / F7 / F8 | Previous / Play-Pause / Next |
| FN + F9 / F10 / F11 | Mute / Volume down / Volume up |
| FN + F12 | Game Mode |
| FN + ↑ / ↓ | LED brightness |
| FN + ← / → | LED mode |
| Alt / Win | ⌘ Command / ⌥ Option |

## Why it's needed

The FN layer is handled by the keyboard's firmware, so in theory no driver is needed. The firmware, however, only enables it when the keyboard interfaces are in HID **report protocol**. Linux and Windows leave them in that mode. macOS leaves interfaces 0 and 2 in **boot protocol**, the minimal BIOS-compatible mode, and in that mode FN does nothing.

`hyperxd` is a small background agent. Each time the keyboard connects, and each time the Mac wakes from sleep, it does two things:

1. Sends the standard HID `SET_PROTOCOL(report)` request to interfaces 0 and 2, then checks the result with `GET_PROTOCOL`.
2. Applies the Alt ⇄ Win swap with `hidutil`. The swap affects only this keyboard.

It needs no special permissions and never writes anything to the keyboard except that standard request.

## Requirements

- macOS 13 or later
- Swift toolchain (Xcode or Command Line Tools)

## Install

```sh
./scripts/install.sh
```

This builds `hyperxd` and installs it as `~/Applications/HyperXMac.app`. It also registers it as a LaunchAgent (`local.hyperxmac.hyperxd`), which starts at login and restarts if it crashes.

Log: `~/Library/Logs/hyperxd.log`. When it works you'll see:

```
Report protocol enabled: FN layer active
Alt⇄Win mapping applied
```

## Uninstall

```sh
./scripts/install.sh uninstall
```

This stops and removes the agent and clears the Alt ⇄ Win mapping. The next time the keyboard is reconnected, macOS will leave it in boot protocol again.

## Troubleshooting

- **FN stopped working:** unplug and replug the keyboard, or restart the agent with `launchctl kickstart -k gui/$(id -u)/local.hyperxmac.hyperxd`. Then check the log.
- **Check the active key mapping:**
  `hidutil property --matching '{"VendorID":0x0951,"ProductID":0x16D2}' --get UserKeyMapping`

## Project layout

```
Package.swift
Sources/HyperXUSB/   C: USB control requests (SET/GET_PROTOCOL) via IOKit
Sources/hyperxd/     Swift: the agent (connect/wake triggers, hidutil mapping)
scripts/install.sh   build + install / uninstall
```

## License

[MIT](LICENSE)

## Disclaimer

This is an independent project. It is not affiliated with or endorsed by HP Inc. or HyperX. HyperX is a trademark of HP Inc. Other trademarks belong to their respective owners.

This software is provided "as is", without warranty of any kind. Use it at your own risk. The author is not responsible for any damage, data loss, malfunction or other consequences arising from its use, including any effect on your keyboard or your computer.
