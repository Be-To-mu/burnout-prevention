"""Narration + word timings + the beat grid every scene and the music share.

usage: build_voice.py <dir holding kokoro-v1.0.onnx and voices-v1.0.bin> [ids...]
Writes public/vo/<id>.wav and src/timing.json.
"""
import json, re, sys
from pathlib import Path
import numpy as np, soundfile as sf
from scipy.signal import resample_poly
from kokoro_onnx import Kokoro
from pocketsphinx import Decoder

ROOT = Path(__file__).resolve().parent.parent
MODELS, only = Path(sys.argv[1]), sys.argv[2:]
VOICE, SPEED, SR = "af_heart", 1.04, 24000
EXTRA = {"doula": "D UW L AH", "doula's": "D UW L AH Z", "cv": "S IY V IY", "scaries": "S K EH R IY Z",
         "coworker's": "K OW W ER K ER Z", "boss's": "B AO S IH Z", "burnout": "B ER N AW T", "appraisal": "AH P R EY Z AH L"}

kokoro = Kokoro(str(MODELS / "kokoro-v1.0.onnx"), str(MODELS / "voices-v1.0.bin"))
decoder = Decoder(lm=None, samprate=16000, loglevel="FATAL")
for w, p in EXTRA.items():
    if decoder.lookup_word(w) is None: decoder.add_word(w, p, True)

def trim(a, thr=0.008, pad=0.03):
    on = np.where(np.abs(a) > thr)[0]
    return a[max(0, on[0] - int(pad * SR)): on[-1] + int(pad * 2 * SR)]

def align(audio, text):
    """[[display token, start, end]] in seconds from the start of `audio`."""
    tokens = text.split()
    parts = [[p for p in re.split(r"-", re.sub(r"[^a-z'\-]", "", t.lower().strip("'\".,:?!"))) if p] for t in tokens]
    flat = [p for ps in parts for p in ps]
    missing = [p for p in flat if decoder.lookup_word(p) is None]
    assert not missing, f"add phones for {missing}"
    pcm = (np.clip(resample_poly(audio, 2, 3), -1, 1) * 32767).astype("<i2")
    pcm = np.concatenate([np.zeros(3200, "<i2"), pcm, np.zeros(3200, "<i2")])
    decoder.set_align_text(" ".join(flat))
    decoder.start_utt(); decoder.process_raw(pcm.tobytes(), full_utt=True); decoder.end_utt()
    segs = [(s.start_frame / 100 - .2, (s.end_frame + 1) / 100 - .2) for s in decoder.seg() if s.word[0] not in "<([" ]
    assert len(segs) == len(flat), (text, len(segs), len(flat))
    out, i = [], 0
    for t, ps in zip(tokens, parts):
        out.append([t, round(max(0, segs[i][0]), 3), round(min(len(audio) / SR, segs[i + len(ps) - 1][1]), 3)]); i += len(ps)
    return out

def grid(reveal, bpm):
    """Bend the tempo slightly so a beat lands exactly on the reveal."""
    n = max(2, round(reveal * bpm / 60))
    if n % 2: n = n + 1 if abs(reveal * bpm / 60 - (n + 1)) < abs(reveal * bpm / 60 - (n - 1)) else n - 1
    return reveal / n

scripts = json.loads((ROOT / "scripts.json").read_text())
path = ROOT / "src/timing.json"
timing = json.loads(path.read_text()) if path.exists() else {}
(ROOT / "public/vo").mkdir(parents=True, exist_ok=True)
for vid, s in scripts.items():
    if vid == "_doc" or (only and vid not in only): continue
    if s.get("silent"):
        beat = grid(s["reveal"], s["bpm"]); lines, vo_end = [], 0
        reveal, logo = s["reveal"], round(s["logo"] / beat) * beat
    else:
        track, lines, t = np.zeros(0), [], s.get("silentHook", 0.22)
        nh = len(s["hook"]); reveal = None
        for i, text in enumerate(s["hook"] + s["vo"]):
            gap = s.get("gaps", {}).get(str(i), 0 if i == 0 else (0.38 if i == nh else 0.16))
            t += gap
            audio = trim(kokoro.create(text.strip("'").replace("'on'", "on"), voice=VOICE, speed=SPEED, lang="en-us")[0])
            if i == nh: reveal = max(0.5, t - 0.12)
            start = int(t * SR)
            track = np.concatenate([track, np.zeros(max(0, start + len(audio) - len(track)))])
            track[start:start + len(audio)] += audio
            lines.append({"text": text, "hook": i < nh, "words": [[w, round(a + t, 3), round(b + t, 3)] for w, a, b in align(audio, text)]})
            t += len(audio) / SR
        vo_end = t; beat = grid(reveal, s["bpm"])
        logo = np.ceil((vo_end + s["hold"] - 0.1) / beat) * beat
        sf.write(ROOT / f"public/vo/{vid}.wav", track / np.abs(track).max() * 0.89, SR)
    timing[vid] = {"name": s["name"], "beat": round(beat, 5), "reveal": round(float(reveal), 3), "voEnd": round(vo_end, 3),
                   "logo": round(float(logo), 3), "end": round(float(logo) + 2.2, 3), "lines": lines, "voice": not s.get("silent", False)}
path.write_text(json.dumps(timing, indent=1))
for k, v in timing.items():
    print(k, f"{60 / v['beat']:.0f}bpm reveal {v['reveal']} voEnd {v['voEnd']} logo {v['logo']} end {v['end']}")
