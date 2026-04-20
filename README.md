# joycon-mac

Control macOS with a Switch-style Bluetooth controller. Cursor, scroll,
clicks, system shortcuts — all bindable in ~15 lines of Swift.

Currently supports:
- **PDP "Lic Pro Controller"** (VID `0x0E6F`, PID `0x0186`) via raw IOHID
  using the standard Switch "simple HID" report `0x3F` — no init handshake.
- **Nintendo Pro Controller** via `GameController.framework`.
- **Real Joy-Cons:** read [Why Joy-Cons don't work on macOS](#why-joy-cons-dont-work-on-macos)
  before opening an issue.

Pure SwiftPM, zero dependencies. macOS 14+ on Apple Silicon.

## Run

```sh
git clone https://github.com/GindaChen/joycon-mac
cd joycon-mac
swift run JoyConMac
```

First time you press a button, macOS prompts for **Accessibility** (cursor /
keystrokes) and, for the PDP path, **Input Monitoring** (raw HID). Grant both
to `.build/debug/JoyConMac`.

## Pairing

System Settings → Bluetooth → pair the controller normally. The PDP Lic Pro
shows up as **"Lic Pro Controller"**; the Nintendo Pro Controller shows up as
**"Pro Controller"**.

If your Switch is nearby and the controller refuses to enter pairing mode,
either move the Switch out of range or unpair from it first — Switch
controllers only remember one host at a time.

## Default bindings

| Input          | Action                       |
|----------------|------------------------------|
| Right stick    | Mouse cursor                 |
| Left stick     | Scroll wheel (2-axis)        |
| A              | Left click (hold = drag)     |
| B              | Right click                  |
| X              | Space                        |
| Y              | Return                       |
| Dpad           | Arrow keys                   |
| L / R          | Shift+⌘⇥ / ⌘⇥ (app switcher) |
| ZL / ZR        | Mission Control              |
| − / +          | Escape                       |
| Home           | ⌘Space (Spotlight)           |

Edit `Sources/JoyConMac/Bindings.swift` — each binding is one closure of
`(pressed: Bool, injector: InputInjector) -> Void`, so you can do multi-key
macros, AppleScript, HTTP calls, anything.

`cursorSpeed` and `scrollSpeed` are also in `Bindings.swift`. Deadzone is in
`PDPController.tickCursor()` (`dz = 0.15`).

## Adding another controller

The PDP path is ~150 lines. To support another third-party Switch clone:

1. Find its USB VID/PID with `system_profiler SPBluetoothDataType`.
2. Add it to the `matches` array in `PDPController.init`.
3. If it speaks the same `0x3F` report (most do), you're done. Otherwise
   uncomment the `print("[pdp] \(lo) \(hi) \(hat)")` in `report()`,
   press buttons one at a time, and re-derive the bit positions.

PDP/Lic and similar OEM Switch controllers swap A↔B and X↔Y vs. the official
Nintendo bit assignment — see the comment in `PDPController.report()`.

## Why Joy-Cons don't work on macOS

Tried, hit a wall, documenting the wall:

1. **`GameController.framework` enumerates single Joy-Cons** but never
   delivers input events. Apple's `gamecontrollerd` doesn't send the Nintendo
   `0x03 0x30` subcommand to flip them out of "simple HID" mode into
   `0x30` full-input-report mode.
2. **`IOHIDManager` can't open them either.** `IOHIDManagerOpen` returns
   `kIOReturnNotPermitted` (`0xe00002c5`) for Nintendo VID `0x057E`, even
   under `sudo`, even with `com.apple.security.device.{hid,bluetooth,usb}`
   entitlements ad-hoc-codesigned in. Apple's `gamecontrollerd` claims them
   exclusively at the kernel HID layer and the entitlement gate that
   relinquishes them is only granted to Apple-signed gaming software.
3. **`hidutil list` confirms it** — Apple's own HID tool can't see Joy-Cons
   either, even though `ioreg -r -c IOHIDDevice` does.

Same wall every open-source Joy-Con driver hits on Apple Silicon. The
options that actually work today: Steam Input (signed runtime), App Store
apps with provisioning (e.g. JoyKeyMapper, Intel-only), an 8BitDo USB
adapter that bridges to standard HID, or — the path this repo takes —
use a third-party clone whose VID isn't on Apple's claim list.

## License

MIT.
