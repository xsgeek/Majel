# AMOLED clock (new "ReadyRoom Thing")

Bedside clock and Home Assistant voice assistant on a square AMOLED touchscreen, meant to replace the
ESP32-S3-BOX-3B by the bed and stay lit all night (red on true black, 25% by default). Same behavior as the
[bedroom clock](../bedroom-clock/), with the hardware layer and screen layout redone for this board.

## Hardware

- [Waveshare ESP32-S3-Touch-AMOLED-2.16](https://docs.waveshare.com/ESP32-S3-Touch-AMOLED-2.16): ESP32-S3R8, 16 MB flash,
  8 MB PSRAM, 2.16" 480×480 AMOLED (CO5300), touch (CST9220), 2 mics (ES7210), speaker codec (ES8311)
- Not used yet: clock chip (PCF85063), motion sensor (QMI8658), SD slot, battery and power chip (AXP2101; ESPHome has
  no built-in driver for it)

## Status

Flashed and in Home Assistant since 2026-12-31. The screen works; 5% brightness is too dim to see on this panel, 25% is good.
Voice, speaker and touch are not yet tested.

## Differences from the bedroom clock

- Screen brightness is a command to the panel (no backlight). Same **Screen**, **Screen brightness** and **Screen color**
  controls in Home Assistant.
- **Clock face** in Home Assistant switches between Analog (default) and Digital.
- The clock face moves a few pixels every minute to limit AMOLED burn-in.
- Voice states use a plain dark page in either color; the bright illustrations are gone.
- No hardware mute switch: the GPIO18 key toggles the software **Mute**. The BOOT button acts like a screen tap (hold
  10 s for a factory reset).
- Wi-Fi can be set over USB from the web flasher (`improv_serial`), or through the fallback hotspot.

It is a copy of the bedroom config rather than a package on top of it, so fixes there must be carried over by hand.

## Build and flash

**Back up the factory firmware first**, over USB, before anything else is flashed (`COMx` is the board's port):

    esptool --chip esp32s3 --port COMx --after no-reset read-flash 0 0x1000000 amoled216-factory-backup.bin
    esptool --chip esp32s3 --port COMx verify-flash 0 amoled216-factory-backup.bin

To go back to it: `esptool --chip esp32s3 --port COMx write-flash 0 amoled216-factory-backup.bin`. Keep the backup out of
the repo: it can hold the Wi-Fi password.

Put the wake beep at `esphome/sounds/wake.mp3` (not in the repo), then `esphome compile esphome/readyroom-amoled.yaml`. Flash
`firmware.factory.bin` once over USB with <https://web.esphome.io>; later updates go over Wi-Fi.
