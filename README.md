<img src="Docs/Icon.png" width="112" alt="PadScope app icon">

# PadScope

A native macOS app for checking standard DualSense controllers over USB, calibrating stick centers, and keeping separate profiles for each controller. Built with SwiftUI, Liquid Glass and IOKit. English is the default. Switch to Russian in the sidebar.

[Русское руководство](Docs/README.ru.md) · [Download for Apple silicon](https://github.com/mikhailbartashevich/PadScope/releases/latest)

## Getting started

Use macOS 26 or newer and a USB data cable. The packaged build targets Apple silicon and is signed locally, without Apple notarization. You can also build from source below. PadScope matches standard USB DualSense devices (054c:0ce6). Bluetooth, DualSense Edge and DualShock 4 are outside this version's scope.

1. Connect the controller and select it in the sidebar. Click the pencil to name it and choose a color. The first four positions are visible by default. Plugging in another controller creates a separate entry.
2. Open **Diagnostics**. The controller diagram responds to buttons and stick movement. Trace both rims slowly and squeeze each trigger fully. Reset clears the measured coverage and trigger peaks.
3. Release both sticks and run **Drift test**. The result is the largest radial offset observed over five seconds. Test several releases from different directions. The threshold in **Profiles** only affects the display.
4. To adjust centers, choose **Calibration → Start calibration**. Move both sticks to the highlighted corner, hold briefly and release them completely. Wait for the next arrow. Repeat for all four corners.
5. Check the temporary result in **Diagnostics**. Restart the controller to discard it or use **Save to DualSense** to persist it. The app verifies the settings after the controller reconnects.

**Keep the cable connected throughout calibration and saving.** Close other calibration utilities first. This is an unofficial hardware procedure. An interrupted or incorrect write can affect controller operation. Calibration cannot repair worn or sticking hardware. This app adjusts centers only and does not recalibrate the outer limits.

### Controller colors

PadScope reads the factory finish code once per connection and remembers it for offline use. The artwork and sidebar thumbnail follow the selected controller. For a replacement shell, click the pencil and change **Shell color**. Select **Automatic** to follow the factory code again. The interface accent is independent of the shell.

If a finish is unavailable, the app keeps the previous reading or shows a neutral white illustration marked as unknown. Colors and textures are approximate. Special editions use a palette without their original graphics. [Preview 18 finishes](Docs/Finishes.png). The [artwork notes](Docs/Artwork.md) describe the source image.

### Understanding the readings

The stick position is normalized about 127.5 on each 8-bit axis. The distance from center can exceed 100% on a diagonal. Coverage is the fraction of 72 angular bins that reached at least 90% travel. It measures the sweep you performed and is not a pass/fail score.

### Profiles and privacy

**Save current** creates a named local snapshot. **Apply** loads it temporarily on the same controller. Automatic snapshots preserve the initial settings and any distinct settings seen before a change. The app compares all 12 parameters before writing. A missing, ambiguous or different device identity blocks writes.

Profiles are in `~/Library/Application Support/PadScope/Controllers.json`. Back up this file before moving to another Mac. It contains controller names, colors, thresholds, snapshots, a hash of the device address, a four-character suffix for identification and optional finish codes. Only characters five and six of the serial number are used for finish detection. The full serial number is never stored. PadScope has no network client or analytics.

## Build and test

Install recent Apple Command Line Tools with Swift 6 and the macOS 26 or newer SDK. No external packages or Xcode project are required.

```sh
./test.sh
./build.sh
open dist/PadScope.app
```

The build produces a locally signed app and a ZIP for the build machine's architecture. The core suite uses a fake USB transport. Run `Tools/finishes.sh` to render a sample gallery and a button test in `.build/` without a controller. For an optional read-only hardware check with one connected controller, run `Tools/preview.sh && .build/preview`. This opens a test window, renders both languages under both appearances and runs a drift test. The private test files in `.build/` include controller details. Keep them out of source control.

- `Sources/HID.c` handles USB discovery and input buffering.
- `Sources/Device.swift` implements feature reports, identity checks and write protection.
- `Sources/Model.swift` holds the measurement logic, four-step guide and local storage.
- `Sources/Store.swift` serializes controller operations and verifies reconnects.

Protocol references include the [DualShock Tools DualSense driver](https://github.com/dualshock-tools/dualshock-tools.github.io/blob/main/js/controllers/ds5-controller.js) and its [center calibration sequence](https://github.com/dualshock-tools/dualshock-tools.github.io/blob/main/js/modals/calib-center-modal.js). PadScope is independent of Sony Interactive Entertainment.
