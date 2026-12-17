#!/bin/bash
# WakeWord pipeline driver - trains a microWakeWord model per config.json.
# Working dir (data + .venv): $WW_HOME (default /root/mww); this script can live anywhere.
# Resume-safe: each stage gates on a marker file. Watchdog relaunches it if it dies.
# Verified: a marker is only set if the stage output passes explicit checks
# (file counts, sizes, WAV audio spot-check); every resume re-verifies done stages.
set -u
ROOT="${WW_HOME:-/root/mww}"
cd "$ROOT" || exit 1
source .venv/bin/activate
MARK=.markers
mkdir -p "$MARK"

log() { echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> pipeline.log; }

# ---- output verification per stage (exit 0 = output is real and sane) ----
v_fma() {
    local n; n=$(ls fma_16k 2>/dev/null | wc -l)
    [ "$n" -ge 7000 ] || { echo "only $n files in fma_16k (want >=7000)"; return 1; }
    echo "fma_16k has $n files"
}
v_samples() {
    local n small; n=$(ls generated_samples/*.wav 2>/dev/null | wc -l)
    [ "$n" -ge 900 ] || { echo "only $n wavs in generated_samples (want >=900)"; return 1; }
    small=$(find generated_samples -name '*.wav' -size -2k 2>/dev/null | wc -l)
    [ "$small" -eq 0 ] || { echo "$small suspiciously small (<2KB) wavs"; return 1; }
    python - <<'PYEOF' || return 1
import soundfile as sf, glob, random, sys
import numpy as np
files = sorted(glob.glob('generated_samples/*.wav'))
random.seed(0)
for f in random.sample(files, min(3, len(files))):
    data, sr = sf.read(f)
    dur = len(data) / sr
    rms = float(np.sqrt(np.mean(np.asarray(data, dtype=np.float64) ** 2)))
    if sr < 16000 or dur < 0.5 or rms < 1e-3:
        print(f'bad audio {f}: sr={sr} dur={dur:.2f}s rms={rms:.5f}'); sys.exit(1)
    print(f'spot-check {f}: sr={sr}Hz dur={dur:.2f}s rms={rms:.4f}')
PYEOF
    echo "$n wavs present, none tiny, audio spot-checks passed"
}
v_features() {
    local t v s
    t=$(du -sm generated_augmented_features/training 2>/dev/null | cut -f1)
    v=$(du -sm generated_augmented_features/validation 2>/dev/null | cut -f1)
    s=$(du -sm generated_augmented_features/testing 2>/dev/null | cut -f1)
    { [ "${t:-0}" -ge 50 ] && [ "${v:-0}" -ge 1 ] && [ "${s:-0}" -ge 1 ]; } \
        || { echo "mmap sizes too small: train=${t:-0}MB val=${v:-0}MB test=${s:-0}MB"; return 1; }
    echo "mmap sizes train=${t}MB val=${v}MB test=${s}MB"
}
v_traincfg() {
    local n; n=$(python -c "import json;print(json.load(open('config.json'))['WAKE_WORD_NAME'])" 2>/dev/null)
    [ -n "$n" ] || { echo "cannot read WAKE_WORD_NAME from config.json"; return 1; }
    grep -q "train_dir: trained_models/$n" training_parameters.yaml \
        || { echo "training_parameters.yaml train_dir does not target trained_models/$n"; return 1; }
    echo "training_parameters.yaml targets trained_models/$n"
}
v_train() {
    local n; n=$(python -c "import json;print(json.load(open('config.json'))['WAKE_WORD_NAME'])" 2>/dev/null)
    [ -n "$n" ] || { echo "cannot read WAKE_WORD_NAME from config.json"; return 1; }
    local d=trained_models/$n
    [ -s "$d/best_weights.weights.h5" ] || { echo "missing $d/best_weights.weights.h5"; return 1; }
    [ -s "$d/tflite_stream_state_internal_quant/stream_state_internal_quant.tflite" ] \
        || { echo "missing $d/tflite_stream_state_internal_quant/stream_state_internal_quant.tflite"; return 1; }
    echo "$n: weights + quantized streaming tflite present"
}
v_package() {
    local n; n=$(python -c "import json;print(json.load(open('config.json'))['WAKE_WORD_NAME'])" 2>/dev/null)
    [ -n "$n" ] || { echo "cannot read WAKE_WORD_NAME from config.json"; return 1; }
    local outroot="${WW_OUTPUT:-}"
    if [ -z "$outroot" ]; then
        if [ -d /mnt/c/src/Unsloth/WakeWordWork ]; then outroot=/mnt/c/src/Unsloth/WakeWordWork/output
        else outroot="$ROOT/output"; fi
    fi
    local d="$outroot/$n"
    [ -s "$d/$n.tflite" ] || { echo "missing $d/$n.tflite"; return 1; }
    [ -s "$d/$n.json" ] || { echo "missing $d/$n.json"; return 1; }
    [ -s "$d/$n.yml" ] || { echo "missing $d/$n.yml"; return 1; }
    python - "$d/$n.json" "$n" <<'PYEOF' || return 1
import json, sys
m = json.load(open(sys.argv[1]))
assert m["model"] == sys.argv[2] + ".tflite", "manifest model name mismatch"
assert 0.0 < m["micro"]["probability_cutoff"] <= 1.0, "bad cutoff"
PYEOF
    grep -q "$n.tflite" "$d/$n.yml" || { echo "$n.yml does not reference the model"; return 1; }
    echo "$n: tflite + manifest + esphome yml present and consistent"
}

stage() {
    local name="$1"; local verify="$2"; shift 2
    local marker="$MARK/$name.done"
    # re-verify already-done stages on every resume (trust, but check)
    if [ -f "$marker" ]; then
        local out
        if out=$($verify 2>&1); then
            log "SKIP (done, re-verified: $out): $name"; return 0
        else
            log "RE-VERIFY FAIL: $name ($out) - marker removed, stage will re-run"; rm -f "$marker"
        fi
    fi
    local rf="$MARK/$name.retries"
    local n; n=$(cat "$rf" 2>/dev/null || echo 0)
    if [ "$n" -ge 3 ]; then
        log "GIVEUP: $name failed $n times - human intervention needed"
        touch "$MARK/GAVEUP"
        exit 1
    fi
    echo $((n+1)) > "$rf"
    log "START: $name -> $*"
    "$@" >> pipeline.log 2>&1
    local rc=$?
    if [ $rc -eq 0 ]; then
        local out
        if out=$($verify 2>&1); then
            rm -f "$rf"; touch "$marker"; log "DONE (verified: $out): $name"
        else
            log "VERIFY FAILED: $name ($out) - marker NOT set, stage counts as failure"
            exit 1
        fi
    else
        log "FAIL(rc=$rc): $name - driver exiting, watchdog will retry"
        exit $rc
    fi
}

log "=== driver tick ==="
stage fma_done      v_fma      python convert_fma.py
stage samples_done  v_samples  python gen_samples.py
stage features_done v_features python gen_features.py
stage traincfg_done v_traincfg python make_train_config.py
stage train_done    v_train    python -m microwakeword.model_train_eval --training_config training_parameters.yaml --train 1 --restore_checkpoint 1 --test_tf_nonstreaming 0 --test_tflite_nonstreaming 0 --test_tflite_nonstreaming_quantized 0 --test_tflite_streaming 0 --test_tflite_streaming_quantized 1 --use_weights best_weights mixednet --pointwise_filters "64,64,64,64" --repeat_in_block "1, 1, 1, 1" --mixconv_kernel_sizes "[5], [7,11], [9,15], [23]" --residual_connection "0,0,0,0" --first_conv_filters 32 --first_conv_kernel_size 5 --stride 3
stage package_done  v_package  python export_esphome.py
touch PIPELINE_DONE
log "PIPELINE COMPLETE - artifacts under trained_models/<WAKE_WORD_NAME> and output/<WAKE_WORD_NAME>"
