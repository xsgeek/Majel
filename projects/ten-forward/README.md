# Ten Forward (living room)

Clock and Home Assistant voice assistant for the living room, plus IR remote control, a media player and presence detection.

## Hardware

- Espressif ESP32-S3-BOX-3 full kit ([Adafruit 5835](https://www.adafruit.com/product/5835)): same main unit as the
  bedroom clock, plus the SENSOR dock with IR transmitter/receiver, mmWave radar and temperature/humidity sensor
- Sensor dock pin assignments still to be confirmed against the
  [espressif/esp-box](https://github.com/espressif/esp-box) schematics

## Plan

- [ ] Shared clock + voice config with the bedroom clock (see `shared/`)
- [ ] IR receiver: learn codes from existing remotes
- [ ] IR transmitter: expose TV / soundbar / AC commands to HA as buttons or scripts
- [ ] Media player entity for TTS, announcements and alerts (speaker is small, so not for music)
- [ ] Radar presence: wake the screen when someone's there, blank it when the room is empty; expose as an HA occupancy sensor
- [ ] Temperature/humidity sensors to HA

## Open questions

- What does the living room use for media (Chromecast, Sonos, TV apps)? Decides how much the media player role should do.
