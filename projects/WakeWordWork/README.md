# WakeWordWork — automated custom wake word training

Train [microWakeWord](https://github.com/kahrendt/microWakeWord) models (ESP32/ESPHome wake words)
entirely on local hardware: Piper TTS samples → augmented spectrogram features → MixedNet
training → ESPHome-ready deployment kit. No cloud, no recordings, no babysitting.

**Proven results — three models trained unattended in one day (2026-12-17):**

| Wake word | Recall @ 0 false-accepts/hr | Cutoff | Model | Build time |
|---|---|---|---|---|
| `computer_on` | 98% | 0.74 | 61 KB | ~13 min |
| `hey_computer` | 96% | 0.92 | 61 KB | 12 min 56 s |
| `alexa` | **100%** | 0.95 | 61 KB | **8 min 25 s** |

All: 1,000 synthetic samples, 10,000 steps, voice `en_US-john-medium`, CPU-only
(20-core ARM64 in WSL2 — no GPU needed or used). Timing scales with phrase length:
**~8.5 min for one-word phrases, ~13 min for two-word**. Details in `BENCHMARK.md`.

Each model in `output/<name>/` ships as a deployable kit:
`<name>.tflite` (quantized streaming model) + `<name>.json` (ESPHome manifest) +
`<name>.yml` (ready-to-paste ESPHome snippet) + `<name>_roc.txt` (measured
false-accept/false-reject sweep) + `best_weights.weights.h5` (re-export without retraining).

---

## How it works

`scripts/run_pipeline.sh` runs marker-gated stages; **a stage's done-marker is only set
after its output passes an explicit verify gate** (file counts, sizes, WAV audio
spot-checks, artifact consistency):

```
fma (shared one-time music prep)  →  samples (piper TTS)  →  features (augmentation:
MIT RIRs + FMA + AudioSet + negatives → mmap)  →  traincfg (regenerate training YAML)
→  train (10k steps MixedNet + TFLite export + FARH eval)  →  package (<name>.tflite/.json/.yml)
```

- Resume-safe: every driver tick **re-verifies already-done stages**; a failed re-verify
  re-runs that stage. Stages are idempotent.
- 3 failures on one stage → `.markers/GAVEUP` → pipeline stops and waits for a human
  (instead of looping forever).
- Optional watchdog (`scripts/wakeword_watchdog.sh`): relaunches a dead driver every
  10 minutes, kills stalled stages, and **retires itself when `PIPELINE_DONE` appears**.
- `package` derives `probability_cutoff` from the measured ROC sweep: the highest cutoff
  with **0.000 false accepts/hour** on the ambient (dinner-party) eval set. Lower cutoff =
  more sensitive; the sweep file shows the tradeoff curve.

## Repository layout

```
config.json          working config (currently the alexa run) — edit per wake word
voices_map.json      voice name -> Piper voice download URLs (en_US set)
BENCHMARK.md         measured timings + quality for the three proven runs
requirements.txt     exact python env snapshot (uv pip freeze, py3.12)
scripts/             the whole pipeline
output/              trained models, one folder per wake word (deployable kits)
```

## Prerequisites

- Linux (proven: WSL2 Ubuntu 24.04 ARM64; any x86_64 Linux works — on x86 you may even
  get GPU training, though CPU is all that's needed for these timings)
- `uv` (or pip), Python 3.12, **~60 GB free disk** for one-time data, ~3 GB for the venv
- `ffmpeg`, `wget`, `unzip` on PATH
- Environment variables (all optional; defaults suit the original deployment):
  - `WW_HOME` — working dir holding the data + `.venv` (default `/root/mww`)
  - `WW_OUTPUT` — where `package` writes model kits (default: this repo's `output/` if
    present, else `$WW_HOME/output`). **Point it here to commit results automatically.**
  - `WW_WATCHDOG_LOG` — watchdog heartbeat log path

## One-time setup (~2–3 h, mostly downloads; run inside `$WW_HOME`)

```bash
# 1. sources + venv
git clone https://github.com/kahrendt/microWakeWord src
git clone https://github.com/rhasspy/piper-sample-generator piper-sample-generator
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r requirements.txt
uv pip install --python .venv/bin/python -e ./src

# 2. copy the pipeline scripts into the workdir (they read/write relative to $WW_HOME)
cp <this-repo>/projects/WakeWordWork/scripts/* "$WW_HOME/"

# 3. data prep (idempotent; safe to interrupt and re-run)
bash "$WW_HOME/setup_data.sh"          # negatives + AudioSet + FMA + MIT RIRs (~55 GB)

# 4. voices (reads VOICES from config.json, or pass names explicitly)
python "$WW_HOME/download_voices.py"             # -> voices/en_US-john-medium.onnx
```

`requirements.txt` is an arm64-proven snapshot; on x86_64 the same pins resolve to
CUDA-capable torch/tensorflow builds automatically.

## Train a new wake word (~9–13 min)

1. **Edit `config.json`** (in `$WW_HOME`):

   | Key | Meaning |
   |---|---|
   | `WAKE_WORD_NAME` | slug for dirs/files/markers (`alexa` → `alexa.tflite`) |
   | `WAKE_WORD_DISPLAY` | human-readable name for manifest + yml |
   | `VARIANTS` | pronunciation texts for piper. `,` inserts a natural pause (`"Hey, Computer"`); `.` is **ignored** by piper — use commas or splice silence |
   | `CLIP_DURATION_MS` | **1500** single word, **1800** two words (stride-3 constraint: never 2000) |
   | `VOICES` | list of piper voice names present in `voices/` |
   | `SAMPLES_PER_COMBO` | samples per variant×voice (1000 proven) |
   | `AUTHOR` | manifest author field |
   | `TRAINING_STEPS`, `NEGATIVE_CLASS_WEIGHT`, `EVAL_STEP_INTERVAL` | training knobs (10000 / 20 / 2000 proven) |
   | `USE_DINNER_PARTY_EVAL` | include the hard ambient eval set (+~4 GB RAM during eval) |
   | `PROBABILITY_CUTOFF` | *fallback* only — the deployed cutoff is derived from the ROC sweep |

2. **Reset per-word state** (the shared `fma` prep stays done):
   ```bash
   cd "$WW_HOME"
   rm -f .markers/samples_done.done .markers/features_done.done .markers/traincfg_done.done \
         .markers/train_done.done .markers/package_done.done .markers/*.retries \
         .markers/GAVEUP PIPELINE_DONE
   rm -rf generated_samples generated_augmented_features
   ```

3. **Run** (artifacts land in `$WW_OUTPUT/<name>/`):
   ```bash
   WW_OUTPUT=<this-repo>/projects/WakeWordWork/output nohup bash run_pipeline.sh >> pipeline.log 2>&1 &
   ```

4. **Monitor**: `tail -f pipeline.log`. Progress lines look like
   `Validation Batch #N: ... Mini-Batch #M` → training step = `(N-1)*2000 + M`.
   Pronunciation sanity check: `grep -a "text=" pipeline.log | tail -1` shows the
   phonemes piper actually used — verify them before waiting for training.

5. **Collect**: `output/<name>/` holds the deployable kit. Commit it to this repo.

## Watchdog (optional, recommended for unattended runs)

- **Windows Task Scheduler**:
  `schtasks /create /tn WakeWordWatchdog /tr "<path>\ww_watchdog.cmd" /sc minute /mo 10 /f`
  (edit `ww_watchdog.cmd` if your workdir isn't `/root/mww`)
- **Linux cron**: `*/10 * * * * WW_HOME=/path/to/workdir bash /path/to/workdir/wakeword_watchdog.sh`
- It relaunches dead drivers, kills stages whose log is idle >30 min, warns on low disk,
  stops on `GAVEUP`, and deletes its own scheduler entry when `PIPELINE_DONE` appears.

## ESPHome deployment

Copy `<name>.tflite` and `<name>.json` into your ESPHome project (≥ **2024.7.0**) and use
the snippet in `<name>.yml`:

```yaml
micro_wake_word:
  models:
    - model: alexa.tflite
      probability_cutoff: 0.95
      sliding_window_size: 5
  on_wake_word_detected:
    - voice_assistant.start:
```

`probability_cutoff` is the derived zero-false-accept point; drop it toward the next ROC
sweep entry if you want more sensitivity and can tolerate a few false accepts/hour.
Note: `alexa` is Amazon's trademark — fine for personal/home devices, not for products.

## Troubleshooting & hard-won gotchas

- **`GAVEUP` marker present** → read `pipeline.log`, fix the cause, then
  `rm .markers/GAVEUP .markers/<stage>.retries` and re-run.
- **tensorboard must be installed** — the trainer writes TB summaries at eval boundaries
  and dies with `TBNotInstalledError` at step 2000 without it (it's in requirements.txt).
- **Never hand-edit `training_parameters.yaml`** — the `traincfg` stage owns it. A stale
  `train_dir` once nearly overwrote a different model; the stage now verifies the YAML
  targets `trained_models/$WAKE_WORD_NAME` before training starts.
- **Piper ignores `.` pauses** — `"computer. on"` produces no pause; use `,` or splice
  silence externally.
- `extract_audioset.py` deletes parquet shards as it converts them (resumable + saves
  ~25 GB); it needs pyarrow's `to_pylist` (fixed in-repo; older versions used `pylist`).
- Empty-output failures are structurally impossible now: every stage's verify gate checks
  real artifacts (counts/sizes/audio), and done-stages are re-verified on every resume.
- Watchdog heartbeats: `$WW_WATCHDOG_LOG` (default `/mnt/c/src/Unsloth/WakeWordWork/watchdog.log`).
