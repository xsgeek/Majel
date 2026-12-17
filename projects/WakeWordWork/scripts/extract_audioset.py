import pyarrow.parquet as pq, soundfile as sf, scipy, os, io, glob
import numpy as np, librosa

os.makedirs('audioset_16k', exist_ok=True)
files = sorted(glob.glob('audioset_parquet/*.parquet'))
print('shards to process:', len(files), flush=True)
count = 0
fails = 0

def to_audio(b):
    data, sr = sf.read(io.BytesIO(b))
    return data, sr

for pf in files:
    t = pq.read_table(pf, columns=['audio'])
    rows = t.column('audio').combine_chunks().to_pylist()
    for row in rows:
        try:
            b = row['bytes'] if isinstance(row, dict) else row[0]
            try:
                data, sr = to_audio(b)
            except Exception:
                # fallback: ffmpeg via pydub
                from pydub import AudioSegment
                audio = AudioSegment.from_file(io.BytesIO(b))
                audio = audio.set_frame_rate(16000).set_channels(1)
                data = np.array(audio.get_array_of_samples(), dtype=np.float32) / 32768.0
                sr = 16000
            if data.ndim > 1:
                data = data[:, 0]
            if data.dtype != np.float32:
                data = data.astype(np.float32)
            if sr != 16000:
                data = librosa.resample(data, orig_sr=sr, target_sr=16000)
            peak = np.abs(data).max()
            if peak > 1.0:
                data = data / peak
            scipy.io.wavfile.write(f'audioset_16k/{count}.wav', 16000, (data * 32767).astype(np.int16))
            count += 1
        except Exception as e:
            fails += 1
    print(pf, 'cumulative:', count, 'fails:', fails, flush=True)
    os.remove(pf)

print('AUDIASET EXTRACTED:', count, 'fails:', fails)
