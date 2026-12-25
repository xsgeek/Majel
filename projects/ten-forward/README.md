# Ten Forward (living room)

Clock and Home Assistant voice assistant for the living room, plus IR remote control, a media player and presence detection.

## Hardware

- Espressif ESP32-S3-BOX-3 full kit ([Adafruit 5835](https://www.adafruit.com/product/5835)): same main unit as the
  bedroom clock, plus the SENSOR dock with IR transmitter/receiver, mmWave radar and temperature/humidity sensor
- SENSOR dock parts and pins, from Espressif's BSP
  ([`components/bsp/include/bsp_board.h`](https://github.com/espressif/esp-box/blob/master/components/bsp/include/bsp_board.h)
  and `esp32_bsp_sensor.c`):

  | Part | Chip | Connection |
  |---|---|---|
  | Dock I2C bus | | SCL GPIO40, SDA GPIO41 |
  | Temperature/humidity | AHT30 (driven as AHT20) | I2C, AHT20 address |
  | mmWave radar (5.8 GHz, ~2 m) | MS58-3909S68U4 (AT581X) | I2C for settings; presence output GPIO21 |
  | IR transmitter | IRM-H638T | GPIO39; GPIO44 low enables IR TX |
  | IR receiver | IR67-21C/TR8 | GPIO38 |
  | microSD, 18650 battery slot, charge switch | | not used |

## Status

1. **Done:** flashed with Home Assistant's stock voice assistant firmware over USB (straight into the main unit, not
   through the dock) and added to HA as **Ten Forward Thing**, area Great Room.
2. **Done:** [`esphome/ten-forward-thing.yaml`](esphome/ten-forward-thing.yaml) flashed over Wi-Fi. It pulls in the
   whole bedroom clock config as a package (clock face, Screen color and Screen brightness controls, "Oh, Thing" and the other wake words, wake beep,
   tap to toggle the screen) and adds the SENSOR dock.
3. Next: seat it in the dock and check the sensors; learn IR codes from the living room remotes.

## What the dock adds

| Entity | What it does | Default |
|---|---|---|
| Temperature, Humidity | AHT30 readings, every 60 s | |
| Temperature offset | corrects for the box's own warmth | 0 °C |
| Presence | radar occupancy sensor (stays on 30 s after the last movement) | |
| Radar | turns the radar on or off | on |
| Presence screen | blank the screen when the room is empty, wake it when someone comes in | on |
| Screen off after | how long the room must be empty before the screen blanks | 10 min |
| IR Transmitter, IR Receiver | ESPHome IR proxy: Home Assistant learns and sends remote codes, no reflash needed | |

A screen you turn off with a tap stays off; only a screen the radar blanked comes back with presence.

The voice light commands ("Lights", "Light on", "Light 35%", "Light off") work here too: they act on the light with
the **Main light** label in the box's area.

## Installing it

Build it the same way as the bedroom clock (see [its README](../bedroom-clock/README.md#installing-it)): put the wake
beep at `esphome/sounds/wake.mp3` here as well, then

```sh
esphome run esphome/ten-forward-thing.yaml
```

The include path to the bedroom config and the wake word paths are relative, so build from a full checkout.
Checked: compiles with ESPHome 2026.12.0, about 58% of flash and 39% of RAM.

## Still to do

- [ ] IR: learn codes from the living room remotes (TV, soundbar, AC) and add them to HA
- [ ] Media player role: the speaker is small, so announcements and alerts only

## Open questions

- What does the living room use for media (Chromecast, Sonos, TV apps)? Decides how much the media player role should do.
