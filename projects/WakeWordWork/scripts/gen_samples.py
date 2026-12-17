import os, sys, json, shutil, subprocess

CONFIG = json.load(open('config.json'))
VOICES = CONFIG.get('VOICES', ['en_US-john-medium'])
# start clean so stale files from a previous word/config can never mix in
shutil.rmtree('generated_samples', ignore_errors=True)
os.makedirs('generated_samples', exist_ok=True)
venv_bin = os.path.dirname(os.path.abspath(sys.executable))
sample_idx = 0
for word in CONFIG['VARIANTS']:
    for name in VOICES:
        model = f'voices/{name}.onnx'
        tmp_dir = os.path.abspath(f'tmp_gen_{name}')
        shutil.rmtree(tmp_dir, ignore_errors=True)
        os.makedirs(tmp_dir, exist_ok=True)
        print(f'generating {CONFIG["SAMPLES_PER_COMBO"]} samples: "{word}" with {name}', flush=True)
        subprocess.run(
            ['python', '-m', 'piper_sample_generator',
             word, '--model', os.path.abspath(model),
             '--max-samples', str(CONFIG['SAMPLES_PER_COMBO']),
             '--batch-size', '50', '--output-dir', tmp_dir],
            check=True, cwd='piper-sample-generator',
            env={**os.environ, 'PATH': venv_bin + os.pathsep + os.environ['PATH']})
        n = 0
        for f in sorted(os.listdir(tmp_dir)):
            if f.endswith('.wav'):
                os.rename(f'{tmp_dir}/{f}', f'generated_samples/{sample_idx}.wav')
                sample_idx += 1; n += 1
        print(f'  -> {n} wavs (total {sample_idx})', flush=True)
        shutil.rmtree(tmp_dir, ignore_errors=True)
print(f'TOTAL SAMPLES: {sample_idx}')
