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
5. Check the temporary result in **Diagnostics**. Restart the controller to discard it or choose **Save to DualSense** and confirm with **Write** once. The progress window stays open through writing and verification. PadScope blocks repeat clicks and reports success only after the same controller reconnects with all 12 expected values.

**Keep the cable connected throughout calibration and saving.** Close other calibration utilities first. This is an unofficial hardware procedure. An interrupted or incorrect write can affect controller operation. Calibration cannot repair worn or sticking hardware. This app adjusts centers only and does not recalibrate the outer limits.

### Buttons

Open **Buttons** and press and release each of the 19 controls. Push the sticks down for L3 and R3. Press the touchpad until it clicks. Finger contacts appear separately. A filled dot means held, a check means a complete press and release, and an empty circle means untested. Hover over a control for its count. The check runs on the selected controller while this tab is open. Changing tabs or controllers keeps completed checks for the current connection.

If a control stays silent or stuck, choose **I tried every button** after trying them all. Retry the highlighted controls individually and confirm the second attempt. An unresolved control warrants a cross-check in another app after reconnecting. The test cannot distinguish an electrical fault from a mechanical problem. **Reset** clears only the local test.

### Battery and controller details

Click the battery or open **Info**. The battery level and charging state come from live USB reports. The pad reports ten-percent bands, so ≈15% represents 10–19%. A full charge is explicitly reported. Voltage and the estimated temperature refresh every ten seconds while **Info** is open. Temperature assumes a 10 kΩ NTC thermistor with a beta of 3950. The sensor characteristics are undocumented.

The page also shows the board revision, firmware, audio flags, raw motion readings, touch coordinates and calibration values. **Refresh** rereads the optional identifiers and firmware counters. Supported controllers report usage, charges, connections, errors, stick travel and button activity. A dash means unavailable. Counters may be incomplete and cannot establish remaining battery capacity, button life or stick wear.

### Offline readings

Select a disconnected controller to see its **Offline** status, date and time on all five tabs. Diagnostics and Buttons show the last readings and test results. Calibration shows the values at capture. Profiles marks matching local backups. Info gives firmware and counters their own timestamp because they can be older than the last input. A controller needs to connect once after upgrading to 1.3 to populate this view.

PadScope keeps one automatic snapshot per controller in `~/Library/Application Support/PadScope/LastReadings/`. It updates during use, on disconnect and on normal quit. These files are for display only. Named calibration backups remain in `Controllers.json`. The [Iron Warriors illustration](Docs/Artwork.md#offline-illustration) appears on the welcome screen and in offline diagnostics.

### Controller colors

PadScope reads the factory finish code once per connection and remembers it for offline use. The artwork and sidebar thumbnail follow the selected controller. For a replacement shell, click the pencil and change **Shell color**. Select **Automatic** to follow the factory code again. The interface accent is independent of the shell.

The window background follows the selected profile's shell color. The [Dock icon](Docs/Artwork.md#application-icon) shows the whole Iron Warriors controller. Its armour and background follow the selected connected controller. If you browse an offline profile, the Dock uses the first connected controller in the sidebar. With no controller connected, it returns to the steel finish used in Finder.

If a finish is unavailable, the app keeps the previous reading or shows a neutral white illustration marked as unknown. Colors and textures are approximate. Special editions use a palette without their original graphics. [Preview 18 finishes](Docs/Finishes.png). The [artwork notes](Docs/Artwork.md) describe the source image.

### Understanding the readings

The stick position is normalized about 127.5 on each 8-bit axis. The distance from center can exceed 100% on a diagonal. Coverage is the fraction of 72 angular bins that reached at least 90% travel. It measures the sweep you performed and is not a pass/fail score.

**Drift test** evaluates each released stick separately. The threshold is your profile preference, with a floor at the nearest representable 8-bit center (about 0.55%). An above-threshold peak calls for another test. Move the stick past halfway, release from another direction, then repeat the five-second measurement hands off. A first high peak alone never triggers a calibration or repair recommendation.

The app suggests center calibration after two stable, similarly directed offsets above the limit. The mean vectors must have a cosine above 0.8, with peaks within two percentage points of each mean magnitude. At 12% mean offset the calibration guide cannot capture a release. This case and persistent offset after a new calibration warrant checking the mechanism if gameplay is affected. These are diagnostic heuristics. Confirm suspected faults independently before replacing hardware.

### Profiles and privacy

**Save current** creates a named local snapshot. **Apply** loads it temporarily on the same controller. Automatic snapshots preserve the initial settings and any distinct settings seen before a change. The app compares all 12 parameters before writing. A missing, ambiguous or different device identity blocks writes.

Profiles are in `~/Library/Application Support/PadScope/Controllers.json`. Back up this file before moving to another Mac. It contains controller names, colors, thresholds, snapshots, a hash of the device address, a four-character suffix for identification and optional finish codes. Only characters five and six of the serial number are used for finish detection. Full serial numbers, hardware identifiers and addresses are masked by default in **Info** and kept only in session memory. PadScope has no network client or analytics.

## Build and test

Install recent Apple Command Line Tools with Swift 6 and the macOS 26 or newer SDK. No external packages or Xcode project are required.

```sh
./test.sh
./build.sh
open dist/PadScope.app
```

The build produces a locally signed app and a ZIP for the build machine's architecture. The core suite uses a fake USB transport. Run `Tools/finishes.sh` to render a sample gallery and a button test in `.build/` without a controller. For an optional read-only hardware check with one connected controller, run `Tools/preview.sh && .build/preview`. This opens a test window, renders both languages under both appearances and runs a drift test. The private test files in `.build/` include controller details. Keep them out of source control.

Run `Tools/preview.sh && .build/preview --history` for screenshots of four simulated controllers, both languages and the write dialog without USB. Use `.build/preview --offline` to check the welcome screen and a profile without readings.

- `Sources/HID.c` handles USB discovery and input buffering.
- `Sources/History.swift` stores the latest readings and filters device identifiers.
- `Sources/WriteRequest.swift` tracks a confirmed write through restart and verification.
- `Sources/Device.swift` implements feature reports, identity checks and write protection.
- `Sources/Telemetry.swift` reads battery, firmware and optional usage reports.
- `Sources/ButtonTest.swift` maps digital inputs and tracks press and release events.
- `Sources/Model.swift` holds the measurement logic, four-step guide and local storage.
- `Sources/Store.swift` serializes controller operations and verifies reconnects.

Protocol references include the [Linux PlayStation HID driver](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-playstation.c), the [DualShock Tools DualSense driver](https://github.com/dualshock-tools/dualshock-tools.github.io/blob/main/js/controllers/ds5-controller.js) and its [center calibration sequence](https://github.com/dualshock-tools/dualshock-tools.github.io/blob/main/js/modals/calib-center-modal.js). PadScope is independent of Sony Interactive Entertainment.
