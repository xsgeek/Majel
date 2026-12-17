# Wake words

Custom [microWakeWord](https://github.com/kahrendt/microWakeWord) models for the ESPHome voice devices. Each folder holds a `.tflite` model and its ESPHome manifest (`.json`).

To use one, add it under `micro_wake_word: models:` in a device config, with the path relative to that YAML file:

```yaml
micro_wake_word:
  models:
    - okay_nabu
    - model: ../../../shared/wake-words/computer_on/computer_on.json
```

Then pick it in Home Assistant from the device's **Wake word** select.

## computer_on: "Computer On"

- **Purpose:** a two-word phrase, so a stray "computer" in conversation doesn't wake the device.
- **Training:** trained 2026-12-17 with microWakeWord (mixednet, 26k parameters) on 1,000 Piper TTS samples, 10,000 steps.
- **Size:** 61 KB.
- **Test results (synthetic test set):** at cutoff 0.74, 2% missed wakes and 0 false wakes per hour on the ambient set. Lower cutoffs give more false wakes (0.66 gives 0.19 per hour).
- **Manifest settings:** `probability_cutoff` 0.74, `tensor_arena_size` 45000.
- **Tuning:** if the device misses you, lower `probability_cutoff` in `computer_on.json` and reflash; no retraining needed. If it wakes falsely, raise the cutoff.
- **Licensing:** the training used augmentation and negative datasets (AudioSet, FMA, MIT RIRs, the microWakeWord negative sets) licensed for personal, non-commercial use. Use this model accordingly.
