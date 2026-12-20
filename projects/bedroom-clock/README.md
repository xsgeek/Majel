# Bedroom clock ("ReadyRoom Thing")

Bedside clock with a Home Assistant voice assistant and a display that dims itself.

## Hardware

- Espressif ESP32-S3-BOX-3B ([Adafruit 5883](https://www.adafruit.com/products/5883)): ESP32-S3, 16 MB flash, 16 MB PSRAM,
  2.4" 320×240 touchscreen, 2 mics, speaker, DOCK base
- No ambient light sensor on board. Optional: an I²C lux sensor (BH1750 / VEML7700) on the DOCK expansion header

## Status

1. **Done:** flashed with Home Assistant's stock voice assistant firmware and added to HA. Wake word (on device), speech
   recognition and spoken replies work.
2. **Done:** [`esphome/readyroom-thing.yaml`](esphome/readyroom-thing.yaml), the clock firmware, was flashed over Wi-Fi on
   2026-12-16 and the clock face looks right on the real display. See "Testing" below for what is still unchecked.

## What the clock firmware does

It is the official ESPHome BOX-3 voice assistant config
([esphome/wake-word-voice-assistants](https://github.com/esphome/wake-word-voice-assistants), Apache-2.0) with these changes,
each marked `CLOCK:` in the file:

- **Clock face** on the idle screen: large 12-hour time, a small AM/PM under its right edge, and the date. The time comes from Home Assistant, so it
  follows HA's time zone. The clock stays on screen if Wi-Fi or HA drops, with a small "no HA" / "no Wi-Fi" note. A timer
  still shows its usual progress bar and countdown.
- **Auto dimming** on a schedule: a day brightness and a (much lower) night brightness, switching at the night start and end
  times. The backlight fades over 1.5 s. Until the clock has synced after a power cut it stays at night brightness.
- **Night look:** at night the clock is dim red on black, and the voice states (listening, thinking, replying, error,
  timer finished) use a plain dark page in place of the bright daytime illustrations.
- **Tap to toggle the screen:** tap anywhere on the touchscreen (or press the top-left side button) to turn the screen
  off or back on; it returns to the brightness it had. If a timer is ringing, the tap only silences it. Holding the
  top-left button for 10 s still does a factory reset. The top-center button is the hardware mic mute and can't be
  reused.
- **Wake beep:** a short sound plays the moment a wake word is heard; the box starts listening the instant it ends (about 0.35 s after the wake word). The mic and speaker share one audio bus, so they can't run at the same time. Switch it off with
  **Wake sound** in HA. The sound file is not in this repo (see "Installing it").
- **Mute** keeps the clock visible and adds a "MIC OFF" note.
- **Custom wake words "Oh, Thing", "Computer On" and "Alexa":** models from
  [`shared/wake-words`](../../shared/wake-words), offered alongside Okay Nabu, Hey Mycroft and Hey Jarvis. Pick them in
  the device's two Wake word selects in HA (we run Oh, Thing first and Alexa second).

Note: `readyroom-thing.yaml` is now edited directly. It is no longer regenerated from the upstream file.
[Ten Forward](../ten-forward) pulls this whole file in as a package, so a change here reaches both boxes: rebuild
and flash both.

Controls that appear in Home Assistant on the device (config section):

| Entity | What it does | Default |
|---|---|---|
| Dim mode | Auto (schedule), Day, or Night | Auto |
| Day brightness | % | 70 |
| Night brightness | % (1–30) | 15 (we run it at 5) |
| Night starts / Night ends | schedule | 22:00 / 06:30 |
| Screen | the usual on/off switch (same as the top-left button); the dimming leaves it alone while off | |
| Wake sound | beep when a wake word is heard | on |

Everything stays adjustable from HA, so there's no need to reflash to change times or brightness.

## Installing it

Compile on a PC, then send it to the box over Wi-Fi (HA's own build takes about 45 minutes on a Green).

```powershell
pip install esphome        # Python 3.13 or earlier; 3.14 has no wheels for some dependencies yet
cd projects/bedroom-clock/esphome
esphome run readyroom-thing.yaml --device esp32-s3-box-3-XXXXXX.local   # XXXXXX = last six digits of the box's MAC
```

Before building, put the wake beep at `esphome/sounds/wake.mp3` (MP3, FLAC or WAV, keep it under a second). The
`sounds/` folder is git-ignored, so use any sound you like without publishing it.

Wi-Fi credentials are not in the file. The box keeps the ones it was set up with, so no `secrets.yaml` is needed.
Over-the-air updates keep the box's existing Home Assistant connection.

## Testing

- **Checked:** `esphome config` passes and the firmware compiles (ESPHome 2026.12.0; about 55% of flash, 36% of RAM).
- **Checked on the box:** the day clock face (time, AM/PM, date) looks good.
- **Not yet checked on the box:** night mode, timers and the dimming schedule. Open points: the layout (the active-timer box
  overlaps the top of the clock while a timer runs), whether the backlight flickers at very low brightness (try changing
  Night brightness, or the `ledc` frequency), and the colors at night.
- Touch: any tap toggles the screen; there are no on-screen buttons. The touch chip shares its reset line with the display,
  so the firmware sets it up after the display (`setup_priority: 500`). Keep that, or taps stop working after some restarts.
- The speaker volume is not scheduled. Lower it at night from HA if needed.

## Ideas for later

- [ ] Light-sensor dimming with an I²C lux sensor on the DOCK header
- [ ] Sun-based schedule (sunset/sunrise) instead of fixed times
- [ ] Alarm or next calendar event on screen

## Hardware notes

- The top-center button is the hardware mic mute; the firmware only sees its state.
- The green power LED on top is not wired to a GPIO, so it can't be dimmed in software. Cover it if it bothers you at night.
