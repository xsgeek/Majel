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

## Plan

- [ ] Shared clock + voice config with the bedroom clock (see `shared/`)
- [ ] IR receiver: learn codes from existing remotes
- [ ] IR transmitter: expose TV / soundbar / AC commands to HA as buttons or scripts
- [ ] Media player entity for TTS, announcements and alerts (speaker is small, so not for music)
- [ ] Radar presence: wake the screen when someone's there, blank it when the room is empty; expose as an HA occupancy sensor
- [ ] Temperature/humidity sensors to HA

## Open questions

- What does the living room use for media (Chromecast, Sonos, TV apps)? Decides how much the media player role should do.
