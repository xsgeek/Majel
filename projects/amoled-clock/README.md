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
Voice, speaker, touch and the keys have been tried on the clock and work.

## Differences from the bedroom clock

- No colors are fixed in the firmware. **Day look** and **Night look** in Home Assistant are color pickers with a brightness
  slider each (they show up as lights), and **Screen mode** (Day / Night) picks which one the clock uses. The dimmer parts
  of the face are shades of the chosen color. These replace the bedroom clock's Screen color and Screen brightness.
- Brightness is a command to the panel (no backlight). **Screen** still switches the display on and off.
- **Clock face** in Home Assistant switches between Analog (default) and Digital.
- The clock face moves a few pixels every minute to limit AMOLED burn-in.
- Voice states use a plain dark page in either color; the bright illustrations are gone.
- The two free keys are event entities in Home Assistant, **Side button** (GPIO18) and **Boot button**, each with short,
  double and long presses to use in automations. On the clock itself, a long press of the side key toggles **Mute** (there
  is no hardware mute switch), and holding BOOT for 30 s does a factory reset. PWR belongs to the power chip.
  With the speaker on top and the keys on the left of the screen, top to bottom: GPIO18, PWR, BOOT.
- **Button guide:** the ESPHome action `show_button_guide` puts a reminder of what each key does on the screen for 30 s, or
  until a tap. Home Assistant supplies the words, so they can match its automations.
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
