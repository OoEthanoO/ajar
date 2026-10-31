# Breadboard prototype: parts and wiring

## Parts

- **ESP32-C6 development board.** The firmware's defaults match Espressif's
  ESP32-C6-DevKitC-1, which is the Arduino board "ESP32C6 Dev Module". Other C6
  boards work too. Set `AJAR_SDA` and `AJAR_SCL` in `firmware/ajar/ajar.ino` to
  their I2C pins.
- **Sensirion SCD41 on a breakout board.** Adafruit, SparkFun and Sensirion all
  sell one. Buy a breakout, not the bare sensor, which is a tiny surface-mount
  part. Many breakouts have a STEMMA QT / Qwiic connector. A cable with that
  connector on one end and header pins on the other saves soldering.
- Breadboard and jumper wires.
- A USB-C cable that carries data, not just power.

## Wiring (ESP32-C6-DevKitC-1)

| SCD41 breakout | ESP32-C6 pin |
|---|---|
| VIN / VDD | 3V3 |
| GND | GND |
| SDA | GPIO 23 |
| SCL | GPIO 22 |

- Power the sensor from **3V3**, not 5V.
- Breakout boards include the I2C pull-up resistors, so you don't need to add
  any.
- GPIO 8 drives the board's RGB LED, which the firmware uses to show air
  quality. Leave it free.

## Checking it

1. Flash the firmware (see the README) and open the serial monitor at
   115200 baud.
2. A working sensor prints its serial number, then a reading every 5 seconds.
3. The board prints the name it advertises, such as `Advertising as "Ajar 3F2A"`.
   Each board has its own name, so write it on the board or its case. That's
   how a teacher tells their monitor apart from the next classroom's in the
   app.
4. If you see "No SCD41 found", check the four wires and the pin numbers. The
   board then runs in demo mode, and its name ends in "(demo)".
5. The LED turns green below 800 ppm, amber from 800 ppm and red from 1200 ppm.
   Breathe gently on the sensor to watch it change.

The DevKitC-1 has two USB-C ports. Serial output appears on the one labelled
UART. To use the other one, see the CDC note in the README.
