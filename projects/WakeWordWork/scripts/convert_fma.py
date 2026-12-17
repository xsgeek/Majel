import os, glob
import numpy as np, scipy.io.wavfile
from pydub import AudioSegment
from tqdm import tqdm

os.makedirs('fma_16k', exist_ok=True)
done = set(os.listdir('fma_16k'))
count = 0
for mp3 in tqdm(sorted(glob.glob('fma/fma_small/**/*.mp3', recursive=True))):
    stem = os.path.splitext(os.path.basename(mp3))[0]
    if stem + '.wav' in done:
        continue
    try:
        audio = AudioSegment.from_mp3(mp3).set_frame_rate(16000).set_channels(1)
        samples = np.array(audio.get_array_of_samples(), dtype=np.int16)
        scipy.io.wavfile.write(f'fma_16k/{stem}.wav', 16000, samples)
        count += 1
    except Exception:
        pass
print('FMA converted:', count)
