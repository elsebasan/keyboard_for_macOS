# CLAUDE.md

macOS support for the HyperX Alloy FPS Pro keyboard (USB VID `0x0951`, PID `0x16D2`). See README.md for user-facing docs.

## Commands

- Build: `swift build -c release`
- Install and restart the agent after any change: `./scripts/install.sh`. This rebuilds, copies the binary into `~/Applications/HyperXMac.app`, ad-hoc signs it, and reloads the LaunchAgent `local.hyperxmac.hyperxd`.
- Uninstall: `./scripts/install.sh uninstall`
- Logs: `tail ~/Library/Logs/hyperxd.log`
- Restart only: `launchctl kickstart -k gui/$(id -u)/local.hyperxmac.hyperxd`

There are no tests. To verify a change, reinstall, check the log, then have the user press FN+↑/↓ (brightness) and FN+F7 (media). Only the user can confirm the physical result.

## Architecture

- `Sources/HyperXUSB` (C, IOKit USB). Exposes `hx_enable_report_protocol()`, which sends HID `SET_PROTOCOL(report)` to interfaces 0 and 2 and verifies the result with `GET_PROTOCOL`. It uses `DeviceRequest` on the `IOUSBHostDevice` without opening it, so the keyboard keeps working and no permissions are needed.
- `Sources/hyperxd` (Swift). Runs in the background and uses `CFRunLoopRun()`.
  - Triggers: an IOKit matching notification on `IOHIDDevice` (VID/PID), debounced 0.8 s because the 3 interfaces appear together, and `NSWorkspace.didWakeNotification`.
  - Each trigger runs `setUpKeyboard()`, which re-applies the report protocol (retried up to 5 times) and the Alt ⇄ Win swap via `/usr/bin/hidutil` `UserKeyMapping`.

## Key facts (hard-won, don't re-investigate)

- **Root cause of the dead FN layer:** macOS leaves if0 and if2 in HID boot protocol, and in boot mode the firmware disables FN. Linux and Windows use report protocol. FN, media keys and brightness are all handled in firmware. The host only has to enable report mode.
- **Ruled out:** LED output reports and the idle rate (macOS sets 24 ms, Linux sets 0) have no effect on FN.
- **HID interfaces:**
  - if0: boot keyboard. It also has a 64-byte vendor feature report.
  - if1: Consumer page, report ID 3 for media keys, plus vendor page `0xFF1C` feature report ID 4. This is probably the lighting channel, but its protocol is unknown.
  - if2: NKRO bitmap.
- The FN key itself is never reported to the host.
- Protocol state resets on replug and USB reset. That is why hyperxd re-applies it on every connect and every wake.

## Constraints

- Never write unknown commands to the vendor feature reports. The lighting protocol is unknown and guessing could brick the keyboard. Only use standard HID class requests.
- A desktop app for brightness control has been deferred by the user. Brightness already works with FN+↑/↓.
- The user writes in Spanish. All code, comments, log messages and docs are in English.
