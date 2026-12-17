# Wake Word Training Benchmark — this machine

Host: Windows ARM64 (WSL2 Ubuntu 24.04), 20-core CPU, TF 2.22 CPU-only, RTX Spark N1X (unused — TF has no aarch64 GPU build)
Pipeline: microwakeword mixednet (~26k params), 1,000 TTS samples/word, 10,000 steps, en_US-john-medium voice

## Measured end-to-end run: "Hey Computer" (2026-12-17, 11:35:57 -> 11:48:53)
First fully automated run: zero failures, zero human intervention, all verify gates passed.

| Stage                        | Duration   | Notes                                  |
|------------------------------|-----------:|----------------------------------------|
| fma_done                     | skipped    | shared one-time prep, re-verified only |
| samples_done (1,000 clips)   | 2 min 52 s | piper TTS                              |
| features_done (augmentation) | 19 s       | -> 754 MB mmap                         |
| traincfg_done                | <1 s       | regenerates training YAML              |
| train_done (10k steps + export + FARH eval) | 9 min 45 s | includes TFLite conversion |
| package_done (tflite+json+yml) | <1 s     | cutoff auto-derived from ROC           |
| **TOTAL per new wake word**  | **12 min 56 s** |                                |

Cross-check: computer_on train stage alone = 9 min 27 s (10:26:16 -> 10:35:43) — consistent.
Correction: the earlier "~11 min" figure undercounted sample generation (~3 min, not ~35 s).

## One-time data prep (shared, already paid for)
- AudioSet extraction (25 GB -> ~18.7k clips): ~1.5-2 h
- FMA small conversion (8,000 mp3): ~45-50 min
- Negative datasets (~25 GB): download-bound

## Model quality
- computer_on: 98% recall @ 0.000 FARH (cutoff 0.74); val recall@no-FARH 98.4%
- hey_computer: 96% recall @ 0.000 FARH (cutoff 0.92, auto-derived);
  97% recall @ 0.187 FARH (cutoff 0.68). Slightly harder phrase ("hey" is acoustically common).
- Model size: ~61 KB quantized streaming TFLite each

## Reliability features proven in production runs
- Marker-gated resume-safe stages; re-verify on every driver tick
- Output verify gates per stage (counts, sizes, WAV spot-checks, artifact consistency)
- Watchdog: 10-min scheduled task, auto-restarts dead stages, GAVEUP after 3 failures, self-deletes on PIPELINE_DONE
- package stage auto-derives probability_cutoff = highest cutoff with 0.000 false accepts/hr

## Run 2: "Alexa" (2026-12-17, 13:04:54 -> 13:13:19) — NEW RECORD: 8 min 25 s
Single word -> CLIP_DURATION_MS 1500 (vs 1800), same john voice, 1,000 samples, 10k steps.

| Stage | Duration | Notes |
|---|---|---|
| samples (1,000 clips) | 34 s | single word synthesizes ~5x faster than "Hey, Computer" (2m52s) |
| features | 31 s | |
| traincfg / package | <1 s each | |
| train + export + FARH eval | 7 min 20 s | shorter clips -> less data per step |
| **TOTAL** | **8 min 25 s** | zero failures, zero intervention |

Quality: PERFECT on eval — cutoff 0.95 gives 100% recall (frr=0.0000) with 0.000 false
accepts/hr; ROC AUC 0.00000 (minimization convention). "Alexa" is phonetically distinctive
(/x s/ cluster), making it the easiest of the three phrases tested.

Timing scales with phrase length: 1 word ~8.5 min, 2 words ~13 min (samples + train dominate).
