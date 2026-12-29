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
- **No schedules in the firmware.** The clock only offers controls: **Screen color** (White or Red), **Screen
  brightness** (%) and **Screen** (on/off). Home Assistant decides when each changes, for example from weekly schedules,
  so changing times never needs a reflash. Brightness changes fade over 1.5 s.
- **Red look:** with Screen color set to Red the clock is red on black, and the voice states (listening, thinking,
  replying, error, timer finished) use a plain dark page in place of the bright illustrations.
- **Tap to toggle the screen:** tap anywhere on the touchscreen (or press the top-left side button) to turn the screen
  off or back on; it comes back at Screen brightness. If a timer is ringing, the tap only silences it. Holding the
  top-left button for 10 s still does a factory reset. The top-center button is the hardware mic mute and can't be
  reused.
- **Wake beep:** a short sound plays the moment a wake word is heard; the box starts listening the instant it ends (about 0.35 s after the wake word). The mic and speaker share one audio bus, so they can't run at the same time. Switch it off with
  **Wake sound** in HA. The sound file is not in this repo (see "Installing it").
- **Cancel a misheard wake word:** while the assistant is busy (wake beep, listening, thinking or replying), a tap
  (or a double tap) or the mute button stops it at once with no sound and goes back to the clock; the screen stays
  on. Saying "never mind" while it listens also works (built into HA). For more phrases, see "Home Assistant side".
  Cancelling can't undo an action HA has already carried out.
- **Mute** (the HA switch or the top-center button) keeps the clock visible and adds a "MIC OFF" note. The button's
  state shows in HA as **Mute button**. Unmuting with the button also clears the HA Mute switch, so pressing the
  button twice always brings the mic back (we use this with a "good night" phrase that sets the HA Mute switch
  without the button's red LED; HA clears it again at sunrise).
- **Custom wake words "Oh, Thing", "Computer On" and "Alexa":** models from
  [`shared/wake-words`](../../shared/wake-words), offered alongside Okay Nabu, Hey Mycroft and Hey Jarvis. Pick them in
  the device's two Wake word selects in HA (we run Oh, Thing first and Alexa second).

Note: `readyroom-thing.yaml` is now edited directly. It is no longer regenerated from the upstream file.
[Ten Forward](../ten-forward) pulls this whole file in as a package, so a change here reaches both boxes: rebuild
and flash both.

Controls that appear in Home Assistant on the device (config section):

| Entity | What it does | Default |
|---|---|---|
| Screen color | White, or Red (red on black, with plain dark voice pages) | Red |
| Screen brightness | % (1–100), used whenever the screen is on | 5 |
| Screen | the usual on/off switch (same as a tap or the top-left button) | on |
| Wake sound | beep when a wake word is heard | on |

The values are kept across a power cut, so the clock wakes up as it was until HA next sets them.

### Home Assistant side (an example)

We drive the controls from three weekly **Schedule** helpers (Settings → Devices & services → Helpers), each with its
own times per weekday, and one automation:

- *red screen* schedule: on = Screen color Red, off = White
- *dim screen* schedule: on = a dim level, off = a bright level (two Number helpers, e.g. 5% and 45%)
- *screen follows light* schedule: on = the screen is on only while the room's light is on; when it turns off, the
  screen comes back on

The automation sets all three whenever a schedule, a level or the room light changes, when HA starts and when the clock
reconnects. A tap still wins until the next change.

Silent cancel phrases: an automation with a **Sentence** trigger ("cancel", "cancel that", "you misheard", "shut up"
and so on) whose only action is **Set conversation response** with an empty text. HA then does nothing and the clock
says nothing, the same as the built-in "never mind".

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
- **Checked on the box (2026-12-25):** Screen color, Screen brightness and the schedule automation above, in every
  combination, by switching the schedules on and off from HA.
- **Not yet checked on the box:** timers. Open points: the layout (the active-timer box
  overlaps the top of the clock while a timer runs), whether the backlight flickers at very low brightness (try changing
  Screen brightness, or the `ledc` frequency).
- Touch: any tap toggles the screen; there are no on-screen buttons. The touch chip shares its reset line with the display,
  so the firmware sets it up after the display (`setup_priority: 500`). Keep that, or taps stop working after some restarts.
- The speaker volume is not scheduled. Lower it at night from HA if needed.

## Ideas for later

- [ ] Light-sensor dimming with an I²C lux sensor on the DOCK header
- [ ] Sun-based schedule (sunset/sunrise) instead of fixed times
- [ ] Alarm or next calendar event on screen

## Hardware notes

- The top-center button is the hardware mic mute; the firmware only sees its state (GPIO1, high = muted). It cuts
  power to the ES7210 mic chip, which forgets its setup, so without help the mic stays deaf after unmuting until a
  restart. The firmware watches the button and, on unmute, sets the ES7210 up again and restarts wake word detection.
- The green power LED on top is not wired to a GPIO, so it can't be dimmed in software. Cover it if it bothers you at night.
