# Ajar

A Bluetooth CO₂ monitor for classrooms, plus the iPhone app that pairs with
it. The plan and the reasons behind it are in [project.md](project.md).

## Layout

| Path | What's there |
|---|---|
| `firmware/ajar/` | ESP32-C6 firmware (Arduino). Reads the SCD41 and publishes readings over Bluetooth. |
| `app/` | SwiftUI iPhone app. The Xcode project is generated from `app/project.yml`. |
| `docs/protocol.md` | The Bluetooth format that the firmware and the app share. |
| `docs/wiring.md` | Parts list and breadboard wiring. |

## Status

Phase 1, prototype (Nov–Dec):

- [x] Bluetooth protocol, using the standard Environmental Sensing Service
- [x] Firmware written and compiling, with a demo mode that runs when no
      sensor is wired
- [x] Bare-bones app: finds the monitor and shows CO₂, temperature and
      humidity. Its demo mode is what runs on the Simulator.
- [x] Order the parts
- [x] Wire the breadboard
- [x] Flash the board and check readings in the serial monitor
- [x] Run the app on an iPhone and see live readings, saved to the
      history once a minute

Phase 2, making the app excellent (Jan–Feb, started early):

- [x] Keep readings on the phone, one a minute, and chart the last two hours
- [x] Alert when the air goes stale: one notification when CO₂ reaches
      1200 ppm, then none until the room airs out below 800 ppm. Readings
      and alerts keep coming while Ajar is in the background.
- [x] Home-screen widget, small and medium. It shows the latest reading and
      what to do, and refreshes when the air changes level (at most every
      15 minutes otherwise, to stay within iOS's refresh budget).
- [x] Pick your classroom's monitor. Each board advertises its own name,
      such as "Ajar 3F2A". The app lists the monitors in range, remembers the
      one you choose, and reconnects only to it. "Change" picks another.

## Firmware

Needs `arduino-cli` with the `esp32:esp32` core (3.3.x) and two libraries:
NimBLE-Arduino (2.x) and Sensirion I2C SCD4x (1.x).

On Apple silicon, Arduino's build runs an Intel-only helper (ctags), so
Rosetta must be installed first:

    softwareupdate --install-rosetta --agree-to-license

Then, from this folder:

    arduino-cli compile --fqbn esp32:esp32:esp32c6 firmware/ajar
    arduino-cli board list
    arduino-cli upload --fqbn esp32:esp32:esp32c6 -p <port> firmware/ajar
    arduino-cli monitor -p <port> -c baudrate=115200

`board list` shows the board's port. Serial output goes to the board's UART
USB port. If you plug into the native USB port instead, add
`--board-options CDCOnBoot=cdc` to both `compile` and `upload`.

Each board advertises its own name, "Ajar" plus the last four hex digits of
its Bluetooth address, such as "Ajar 3F2A". The serial monitor prints it at
startup. Write it on the board, because that's how a teacher picks theirs in
the app.

With no sensor attached, the board adds "(demo)" to its name and sends
simulated readings, so the app can be tested before the sensor arrives.

## App

Needs Xcode 16 or later and XcodeGen (`brew install xcodegen`).

    cd app
    xcodegen generate
    open Ajar.xcodeproj

Run `xcodegen generate` again after adding or removing files. The Simulator
has no Bluetooth, so the app shows demo readings there. To run it on an
iPhone, pick your team under Signing & Capabilities for both the Ajar and
AjarWidget targets. Xcode also has to register the app group
`group.com.ethanyanxu.ajar`, which the app and widget use to share the
latest reading.

The tests in `app/AjarTests` use Swift Testing. Run them with Cmd-U.

The app icon, a door left ajar, is drawn in code by
`app/Tools/MakeAppIcon.swift`. To change it, edit the drawing and run this
from `app/`:

    swift Tools/MakeAppIcon.swift Ajar/Assets.xcassets/AppIcon.appiconset/AppIcon.png
