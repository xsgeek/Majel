# Bedroom clock

Bedside clock with a Home Assistant voice assistant and a display that dims itself.

## Hardware

- Espressif ESP32-S3-BOX-3B ([Adafruit 5883](https://www.adafruit.com/products/5883)): ESP32-S3, 16 MB flash, 16 MB PSRAM,
  2.4" 320×240 touchscreen, 2 mics, speaker, DOCK base
- No ambient light sensor on board. Optional: an I²C lux sensor (BH1750 / VEML7700) on the DOCK expansion header

## Plan

- [ ] Start from the official ESPHome BOX-3 voice assistant config (on-device wake word)
- [ ] Large clock face, time synced from HA; voice states shown as overlays
- [ ] Backlight dimming: sun/schedule-driven from HA first, lux sensor later if needed
- [ ] Night mode: dim red clock, brightens briefly on touch or wake word
- [ ] Optional: alarm / next-event display from HA

## Open questions

- HA voice pipeline: local (Whisper/Piper) or Home Assistant Cloud?
