#!/usr/bin/env python3
"""Download Piper TTS voices into $WW_HOME/voices/.

Usage:
  python download_voices.py                      # voices from config.json "VOICES"
  python download_voices.py en_US-ryan-medium ...   # explicit names

URLs come from voices_map.json (repo root or $WW_HOME); names not in the map
are resolved live from the rhasspy/piper-voices layout using the
<lang>-<speaker>-<quality> convention, e.g.
  en_US-john-medium -> en/en_US/john/medium/en_US-john-medium.onnx
"""
import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))


def find_root():
    for cand in (os.environ.get("WW_HOME"), HERE, os.path.dirname(HERE), os.getcwd()):
        if cand and (os.path.exists(os.path.join(cand, "voices_map.json"))
                     or os.path.exists(os.path.join(cand, "config.json"))):
            return cand
    sys.exit("ERROR: cannot locate workdir (no config.json / voices_map.json found); set WW_HOME")


def resolve_url(name):
    vmap_path = os.path.join(ROOT, "voices_map.json")
    if os.path.exists(vmap_path):
        vmap = json.load(open(vmap_path))
        if name in vmap:
            return vmap[name]
    # fall back to the standard piper-voices URL layout
    try:
        lang, rest = name.split("-", 1)
        speaker, quality = rest.rsplit("-", 1)
    except ValueError:
        sys.exit(f"ERROR: cannot parse voice name '{name}' (expected e.g. en_US-john-medium)")
    lang_short = lang.split("_")[0]
    return (f"https://huggingface.co/rhasspy/piper-voices/resolve/main/"
            f"{lang_short}/{lang}/{speaker}/{quality}/{name}.onnx")


ROOT = find_root()
names = sys.argv[1:] or json.load(open(os.path.join(ROOT, "config.json"))).get(
    "VOICES", ["en_US-john-medium"])
voice_dir = os.path.join(ROOT, "voices")
os.makedirs(voice_dir, exist_ok=True)

for name in names:
    url = resolve_url(name)
    for suffix in ("", ".json"):
        dest = os.path.join(voice_dir, name + suffix)
        if os.path.exists(dest) and os.path.getsize(dest) > 0:
            print(f"skip (present): {dest}")
            continue
        print(f"downloading {url + suffix} ...", flush=True)
        urllib.request.urlretrieve(url + suffix, dest)
        print(f"  -> {dest} ({os.path.getsize(dest):,} bytes)")
print("VOICES READY")
