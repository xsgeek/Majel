#!/bin/bash
# One-time data prep for the WakeWordWork pipeline (~55 GB download, ~2 h on a fast link).
# Idempotent: every block skips if its output already exists; safe to interrupt and re-run.
#
# Usage:  WW_HOME=/path/to/workdir bash setup_data.sh
# The workdir must contain .venv (requirements installed) and the sibling scripts
# (extract_audioset.py, convert_fma.py). Data lands directly in $WW_HOME.
set -u
ROOT="${WW_HOME:-/root/mww}"
cd "$ROOT" || exit 1
PY="$ROOT/.venv/bin/python"; [ -x "$PY" ] || PY=python3
HERE="$(cd "$(dirname "$0")" && pwd)"
# locate helper scripts: next to cwd, or in this script's directory
find_helper() { [ -f "$ROOT/$1" ] && echo "$ROOT/$1" || echo "$HERE/$1"; }
HF_NEG="https://huggingface.co/datasets/kahrendt/microwakeword/resolve/main"

 echo "== [1/4] negative datasets (~25 GB: speech, dinner_party, no_speech) =="
mkdir -p negative_datasets
for z in dinner_party dinner_party_eval no_speech speech; do
  if [ ! -d "negative_datasets/$z" ] || [ -z "$(ls -A "negative_datasets/$z" 2>/dev/null)" ]; then
    wget -q -O "/tmp/$z.zip" "$HF_NEG/$z.zip" || { echo "FAILED: $z.zip"; exit 1; }
    unzip -q "/tmp/$z.zip" -d negative_datasets && rm -f "/tmp/$z.zip"
  else
    echo "  $z: already present"
  fi
done

echo "== [2/4] AudioSet balanced train (~25 GB parquet, 38 shards) =="
if [ ! -f AUDISET_DONE ]; then
  mkdir -p audioset_parquet
  for i in $(seq -w 0 37); do
    f="audioset_parquet/$i.parquet"
    if [ ! -f "$f" ]; then
      wget -q -O "$f" "https://huggingface.co/datasets/agkphysics/AudioSet/resolve/main/data/bal_train/$i.parquet" \
        || { echo "FAILED: shard $i"; exit 1; }
    fi
  done
  "$PY" "$(find_helper extract_audioset.py)" && touch AUDISET_DONE
else
  echo "  AUDISET_DONE present"
fi

echo "== [3/4] FMA small music (~8000 tracks -> 16 kHz) =="
if [ ! -d fma/fma_small ]; then
  mkdir -p fma
  wget -q -O /tmp/fma_small.zip https://os.unil.cloud.switch.ch/fma/fma_small.zip
  echo "ade154f733639d52e35e32f5593efe5be76c6d70  /tmp/fma_small.zip" | sha1sum -c - \
    || { echo "FAILED: fma sha1 mismatch"; exit 1; }
  unzip -q /tmp/fma_small.zip -d fma && rm -f /tmp/fma_small.zip
fi
if [ "$(ls fma_16k 2>/dev/null | wc -l)" -lt 7000 ]; then
  "$PY" "$(find_helper convert_fma.py)"   # resumable: skips already-converted tracks
else
  echo "  fma_16k already populated"
fi

echo "== [4/4] MIT room impulse responses (~270 RIRs @ 16 kHz) =="
if [ -z "$(ls mit_rirs 2>/dev/null)" ]; then
  "$PY" - <<'EOF'
import soundfile as sf, scipy, os, numpy as np
from datasets import load_dataset, Audio
import librosa
output_dir = './mit_rirs'
os.makedirs(output_dir, exist_ok=True)
rir_dataset = load_dataset('davidscripka/MIT_environmental_impulse_responses', split='train')
rir_dataset = rir_dataset.cast_column('audio', Audio(decode=False))
for i, row in enumerate(rir_dataset):
    audio_path = row['audio']['path']
    if audio_path and os.path.exists(audio_path):
        data, sr = sf.read(audio_path)
        if len(data.shape) > 1: data = data[:, 0]
        if sr != 16000: data = librosa.resample(data, orig_sr=sr, target_sr=16000)
        scipy.io.wavfile.write(os.path.join(output_dir, f'rir_{i}.wav'), 16000, (data * 32767).astype(np.int16))
print('MIT RIRs written:', len(os.listdir(output_dir)))
EOF
else
  echo "  mit_rirs already populated ($(ls mit_rirs | wc -l) files)"
fi

echo "DATA PREP COMPLETE"
