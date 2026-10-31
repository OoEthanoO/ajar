# Bluetooth protocol

The monitor is a Bluetooth LE peripheral that uses the Bluetooth SIG's standard
**Environmental Sensing Service**. Because the format is standard, generic
tools such as nRF Connect can read the monitor too, which helps when debugging
the firmware without the app.

## Advertising

| Field | Value |
|---|---|
| Name | `Ajar` and the last four hex digits of the board's Bluetooth address, such as `Ajar 3F2A`. If no sensor was found at startup, the name ends in `(demo)`: `Ajar 3F2A (demo)`. |
| Service UUID | `0x181A` (Environmental Sensing) |

The app scans for the service UUID, not the name. The first time it runs, it
lists every monitor in range by name and signal strength, and the teacher picks
theirs. After that, the app connects only to that monitor, using the identifier
iOS gives it. That identifier differs from phone to phone, so each phone picks
its monitor once.

## Service `0x181A`: Environmental Sensing

All values are little-endian. Each characteristic supports Read and Notify.

| Characteristic | UUID | Format | "Not known" value |
|---|---|---|---|
| CO₂ Concentration | `0x2B8C` | `uint16`, ppm (`0xFFFE` means 65534 or more) | `0xFFFF` |
| Temperature | `0x2A6E` | `sint16`, hundredths of a °C | `0x8000` |
| Humidity | `0x2A6F` | `uint16`, hundredths of a percent | `0xFFFF` |

Until the first measurement, each characteristic holds its "not known" value.

Examples:

- CO₂ bytes `8C 03` → `0x038C` = 908 ppm
- Temperature bytes `9C FF` → `0xFF9C` = −100 → −1.00 °C
- Humidity bytes `A0 0F` → `0x0FA0` = 4000 → 40.00 %

## Update rate

In periodic mode the SCD41 produces a new sample every 5 seconds. The firmware
notifies all three characteristics after each sample. Demo mode also sends a
reading every 5 seconds.

## Not implemented yet

The Environmental Sensing spec also defines descriptors, such as ES Measurement
(`0x290C`), that describe how a value was measured. The prototype leaves them
out. Add them if another app ever needs them.

## Source

UUIDs and formats come from the Bluetooth SIG's published assigned numbers and
GATT Specification Supplement data (`bitbucket.org/bluetooth-SIG/public`,
files `assigned_numbers/uuids/*.yaml` and
`gss/org.bluetooth.characteristic.*.yaml`).
