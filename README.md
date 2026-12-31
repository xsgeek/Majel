# Majel

Hardware and software projects for my home [Home Assistant](https://www.home-assistant.io/) setup. Each device or idea gets its own folder under `projects/`.

## Projects

| Project | Hardware | Status | Summary |
|---|---|---|---|
| [bedroom-clock](projects/bedroom-clock/) | ESP32-S3-BOX-3B (Adafruit 5883) | Planning | Bedside clock with HA voice assistant and auto-dimming display |
| [ten-forward](projects/ten-forward/) | ESP32-S3-BOX-3 + sensor dock (Adafruit 5835) | Planning | Living room: clock, HA voice assistant, IR remote control, media player, presence |
| [amoled-clock](projects/amoled-clock/) | Waveshare ESP32-S3-Touch-AMOLED-2.16 | Testing | Bedside clock and HA voice assistant, always lit; to replace the BOX-3B |

## Layout

```
projects/<name>/      one folder per project
  README.md           what it is, hardware, wiring, status
  esphome/            ESPHome configs (if it's an ESPHome device)
  ha/                 Home Assistant automations, scripts, dashboards
shared/               packages and snippets reused across projects
home-assistant/       copy of the live HA automations, scripts and helpers (refresh with export.py)
```

## Secrets

Never commit real credentials. ESPHome configs reference `!secret` values. Copy
[`secrets.example.yaml`](secrets.example.yaml) to `secrets.yaml` next to the config (or in your ESPHome
config directory) and fill it in. `secrets.yaml` is git-ignored.

A git-ignored `secrets.json` in the repo root holds device logins used by local tooling, kept in sync with a
password manager by hand. Never commit it.
