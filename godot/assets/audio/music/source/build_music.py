"""CAT KINGDOM original score, synthesis and gapless-loop mastering.

Tested: Python 3.14, numpy 2.5.2, scipy 1.18.1, ffmpeg 5.1.9 (libvorbis).
No samples, soundfonts, model/API calls, or network access.
Run from anywhere: python build_music.py [--only forest|village|ruins|boss|night]
"""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import struct
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

ROOT = Path(__file__).resolve().parent.parent
SR = 44100
TAU = 2 * np.pi
PPQ = 960
PROGRAMS = {
    "harp": 46, "flute": 73, "strings": 48, "bass": 43,
    "dulcimer": 15, "bell": 8, "choir": 89, "mallet": 12,
    "brass": 60, "cello": 42, "kick": 0, "snare": 0,
    "hat": 0, "wood": 0, "tom": 0, "shaker": 0,
}
DRUMS = {"kick": 36, "snare": 38, "hat": 42, "wood": 76, "tom": 45, "shaker": 70}
TITLES = {
    "forest": "Тропы под листвой",
    "village": "Огоньки Кошачьей долины",
    "ruins": "Память каменных залов",
    "boss": "Клятва хранителя",
    "night": "Созвездие усов",
}


def compose(kind: str) -> dict:
    """Hand-authored 8-bar harmonic/melodic sentences, four arranged sections."""
    spec = {
        "forest": (84, 3, "A minor / dorian colour", [
            [45, 52, 59, 60, 64], [48, 55, 59, 62, 64],
            [43, 50, 57, 59, 62], [50, 57, 60, 64, 66],
            [41, 48, 55, 57, 60], [48, 55, 59, 62, 64],
            [43, 50, 57, 59, 62], [45, 52, 57, 59, 64],
        ], [
            [76, 79, 81, 83, 81, 76], [79, 76, 74, 71, 74, 76],
            [74, 79, 81, 83, 86, 83], [81, 78, 76, 74, 76, 78],
            [77, 81, 84, 83, 81, 77], [79, 76, 74, 72, 74, 76],
            [74, 71, 69, 71, 74, 79], [76, 74, 71, 69, 0, 0],
        ]),
        "village": (100, 4, "D major", [
            [38, 50, 57, 61, 64], [45, 52, 57, 61, 64],
            [47, 54, 57, 62, 66], [43, 50, 57, 59, 62],
            [40, 52, 55, 59, 62], [45, 52, 55, 61, 64],
            [38, 50, 57, 62, 66], [45, 52, 57, 59, 64],
        ], [
            [74, 78, 81, 78, 76, 74, 73, 74],
            [76, 73, 69, 73, 76, 81, 80, 81],
            [78, 81, 83, 81, 78, 76, 74, 73],
            [74, 71, 67, 71, 74, 78, 76, 74],
            [76, 79, 83, 79, 78, 76, 74, 71],
            [73, 76, 81, 79, 76, 73, 71, 69],
            [74, 78, 81, 86, 83, 81, 78, 76],
            [73, 76, 74, 73, 71, 69, 0, 0],
        ]),
        "ruins": (72, 4, "D minor / suspended", [
            [38, 50, 57, 60, 64], [34, 46, 53, 57, 60],
            [41, 48, 55, 57, 60], [36, 48, 55, 62, 64],
            [43, 50, 57, 58, 62], [34, 46, 53, 57, 64],
            [45, 52, 55, 58, 61], [38, 50, 57, 60, 64],
        ], [
            [74, 0, 81, 0, 77, 76, 0, 0],
            [77, 0, 72, 0, 69, 0, 0, 0],
            [72, 0, 79, 0, 76, 72, 0, 0],
            [74, 0, 76, 0, 79, 0, 0, 0],
            [74, 0, 77, 0, 81, 82, 0, 0],
            [81, 0, 77, 0, 76, 0, 0, 0],
            [73, 0, 76, 0, 79, 82, 0, 0],
            [81, 0, 77, 0, 74, 0, 0, 0],
        ]),
        "boss": (144, 4, "E minor", [
            [40, 52, 55, 59, 64], [36, 48, 55, 59, 64],
            [43, 50, 55, 59, 62], [38, 50, 57, 62, 66],
            [45, 52, 57, 60, 64], [36, 48, 55, 59, 64],
            [35, 47, 54, 57, 63], [35, 47, 54, 59, 63],
        ], [
            [76, 76, 79, 83, 81, 79, 78, 76],
            [79, 79, 83, 84, 83, 79, 76, 74],
            [79, 83, 86, 83, 81, 79, 78, 74],
            [78, 81, 86, 85, 86, 81, 78, 74],
            [81, 84, 88, 86, 84, 83, 81, 79],
            [79, 76, 72, 76, 79, 83, 84, 83],
            [78, 75, 71, 75, 78, 81, 83, 81],
            [78, 75, 78, 81, 83, 81, 78, 75],
        ]),
        "night": (66, 3, "F lydian / A minor", [
            [41, 48, 57, 59, 64], [45, 52, 59, 60, 64],
            [48, 55, 59, 62, 64], [43, 50, 57, 59, 62],
            [41, 48, 55, 57, 64], [40, 47, 55, 59, 62],
            [50, 57, 60, 64, 67], [43, 50, 57, 59, 62],
        ], [
            [81, 0, 83, 84, 0, 88], [83, 0, 81, 76, 0, 0],
            [79, 0, 83, 86, 0, 88], [86, 0, 83, 81, 0, 0],
            [81, 0, 84, 88, 0, 91], [86, 0, 83, 79, 0, 0],
            [84, 0, 81, 79, 0, 76], [81, 0, 79, 74, 0, 0],
        ]),
    }
    bpm, meter, key, harmony, melody = spec[kind]
    events = []

    def note(voice, beat, dur, pitch, gain, pan=0):
        if pitch:
            events.append({"voice": voice, "beat": round(beat, 5), "duration": round(dur, 5),
                           "pitch": pitch, "gain": round(gain, 5), "pan": pan})

    for bar in range(32):
        section, i = divmod(bar, 8)
        b = bar * meter
        chord = harmony[i]
        intensity = [0.82, 0.95, 1.0, 0.9][section]
        upper = chord[1:]
        # Each section has a distinct register, answering voice and orchestration.
        if kind in ("forest", "village"):
            for j, p in enumerate(upper):
                note("strings", b + 0.035 * j, meter - 0.04, p, .042 * intensity,
                     [-.55, .3, -.25, .55][j])
            for step in range(meter * 2):
                idx = [0, 2, 1, 3, 2, 1, 3, 2][step]
                p = upper[idx] + 12
                note("harp", b + step * .5 + .013 * (step % 2), .62, p,
                     (.115 if step % 3 == 0 else .083) * intensity,
                     -.36 + (step % 3) * .3)
            for beat in ([0, 1.5] if meter == 3 else [0, 2]):
                note("bass", b + beat, 1.35, chord[0], .15, -.05)
            for step, p in enumerate(melody[i]):
                # Graceful phrases leave a breath in every two-bar sentence.
                if step == len(melody[i]) - 1 and i % 2 == 1:
                    continue
                if section == 0 and i < 2 and step % 2:
                    continue
                voice = "flute" if kind == "forest" else "dulcimer"
                dur = .78 if step % 3 == 0 else .43
                if kind == "forest" and step in (0, 3):
                    dur = .9
                note(voice, b + step * .5 + .018, dur, p,
                     (.14 if voice == "flute" else .155) * intensity, .13)
            if section in (1, 2) and i % 2 == 1:
                for step in (1, 3, 5):
                    note("bell", b + step * .5, .65, upper[(step // 2) % 4] + 24,
                         .041, -.4)
            if kind == "village":
                for beat in (0, 2):
                    note("kick", b + beat, .3, 36, .12 * intensity)
                    note("wood", b + beat + 1, .12, 76, .055, .22)
                for step in range(8):
                    note("shaker", b + step * .5, .11, 70,
                         .024 if step % 2 else .017, -.23)
                if section == 2:
                    note("flute", b + 2, 1.6, upper[2] + 12, .085, -.2)
            elif section in (1, 2, 3):
                note("wood", b + 1.5, .16, 76, .036, -.35)
        elif kind == "ruins":
            for j, p in enumerate(chord):
                note("choir", b + j * .03, 4.1, p, .044 * intensity,
                     -.6 + j * .28)
            note("cello", b, 3.4, chord[0], .09, -.14)
            for step, p in enumerate(melody[i]):
                note("mallet", b + step * .5, 1.3, p,
                     .14 * intensity if step % 4 == 0 else .1, .3)
            for step in (0, 3, 6):
                note("harp", b + step * .5 + .25, 1.1,
                     upper[step % 4] + 12, .053, -.45)
            if section in (1, 2):
                note("tom", b, .7, 45, .13, -.18)
                if i % 2:
                    note("tom", b + 3.5, .4, 48, .068, .25)
            if section == 2:
                note("strings", b + .5, 3.5, upper[-1] + 12, .043, -.3)
        elif kind == "boss":
            for j, p in enumerate(upper):
                note("strings", b, 3.8, p, .057 * intensity,
                     -.55 + j * .33)
            for step in range(8):
                p = upper[[0, 1, 2, 1, 0, 3, 2, 1][step]]
                note("cello", b + step * .5, .32, p, .11 if step % 2 else .145, -.25)
                note("bass", b + step * .5, .32, chord[0] + (12 if step in (3, 7) else 0),
                     .12 if step % 2 else .16, .02)
            for step, p in enumerate(melody[i]):
                if section == 1 and i < 4 and step % 2:
                    continue
                note("brass", b + step * .5, .41 if step % 2 else .58, p - 12,
                     .125 * intensity, .15)
                if section in (2, 3):
                    note("strings", b + step * .5, .4, p, .047, -.15)
            for beat in (0, 1.5, 2, 3.5):
                note("kick", b + beat, .35, 36, .26 if beat in (0, 2) else .17)
            for beat in (1, 3):
                note("snare", b + beat, .25, 38, .105, .12)
                note("tom", b + beat, .45, 45, .1, -.17)
            for step in range(8):
                note("hat", b + step * .5, .1, 42, .023 if step % 2 else .015, -.3)
            if i == 7:
                for step in (6.5, 7, 7.5):
                    note("tom", b + step * .5, .28, 48 - int(step), .09, .3)
            if section == 2 and i in (0, 4):
                note("bell", b, 3, upper[-1] + 12, .075, .45)
        else:
            for j, p in enumerate(chord):
                note("choir", b + j * .025, 3.3, p, .033 * intensity,
                     -.6 + j * .3)
            for step in (0, 2, 4):
                note("harp", b + step * .5, 1.2, upper[(step // 2) % 4] + 12,
                     .08 * intensity, -.38)
            for step, p in enumerate(melody[i]):
                if section == 0 and i < 2 and step > 2:
                    continue
                note("bell", b + step * .5 + .04, 2.0, p, .104 * intensity, .3)
            if section in (1, 2):
                note("flute", b + .65, 1.7, melody[i][0] - 12, .07, -.18)
            if section == 2 and i % 2:
                note("mallet", b + 2, 1.4, upper[-1] + 12, .052, .48)
    return {"id": kind, "title": TITLES[kind], "bpm": bpm, "beats_per_bar": meter,
            "time_signature": "6/8" if meter == 3 else "4/4", "bars": 32,
            "key": key, "sample_rate": SR, "events": events}


def synth(event: dict, seconds_per_beat: float, seed: int) -> np.ndarray:
    """Continuous envelopes, harmonic-limited oscillators, deterministic timbres."""
    voice = event["voice"]
    hold = event["duration"] * seconds_per_beat
    release = {"strings": .5, "choir": 1.2, "bell": 2.8, "mallet": 1.6,
               "harp": 1.2, "dulcimer": .8, "flute": .18, "cello": .16,
               "brass": .2, "bass": .13}.get(voice, .1)
    t = np.arange(round((hold + release) * SR), dtype=np.float64) / SR
    f = 440 * 2 ** ((event["pitch"] - 69) / 12)
    rng = np.random.default_rng(seed)
    phase0 = rng.uniform(0, TAU)
    if voice in ("harp", "dulcimer", "mallet", "bell"):
        partials = {
            "harp": [(1, 1), (2, .37), (3, .18), (4, .09), (5, .035)],
            "dulcimer": [(1, 1), (2, .4), (3.002, .22), (4.005, .14), (6.01, .06)],
            "mallet": [(1, 1), (2.76, .2), (5.4, .07)],
            "bell": [(1, 1), (2.004, .29), (3.01, .09), (4.18, .035)],
        }[voice]
        decay = {"harp": 1.05, "dulcimer": .9, "mallet": 1.5, "bell": 2.4}[voice]
        x = np.zeros_like(t)
        for ratio, amp in partials:
            if f * ratio < SR * .42:
                x += amp * np.sin(TAU * f * ratio * t + phase0) * np.exp(
                    -t * (1 + .25 * (ratio - 1)) / decay)
        x *= 1 - np.exp(-t / .004)
        # A half-cosine tail reaches zero without cutting off resonant partials.
        x *= .5 + .5 * np.cos(np.pi * np.clip((t - hold) / release, 0, 1))
        x /= 1.4
    elif voice in ("flute", "strings", "choir", "brass", "cello", "bass"):
        attack = {"flute": .075, "strings": .24, "choir": .55,
                  "brass": .04, "cello": .022, "bass": .014}[voice]
        env = (1 - np.exp(-t / attack)) * np.exp(-np.maximum(t - hold, 0) / (release / 5))
        env *= np.minimum(t / .003, 1)
        env *= np.clip((hold + release - t) / .012, 0, 1)
        if voice == "flute":
            vibrato = .003 * np.sin(TAU * 4.7 * t) * (1 - np.exp(-t / .4))
            ph = TAU * f * np.cumsum(1 + vibrato) / SR + phase0
            x = np.sin(ph) + .12 * np.sin(2 * ph) + .035 * np.sin(3 * ph)
            breath = signal.sosfilt(signal.butter(2, [700, 3800], fs=SR,
                                               btype="bandpass", output="sos"),
                                    rng.standard_normal(len(t)))
            x = (x + .018 * breath) * env
        elif voice == "choir":
            x = np.zeros_like(t)
            for detune in (-.002, .0015):
                for h, amp in [(1, .65), (2, .19), (3, .11), (4, .035)]:
                    x += amp * np.sin(TAU * f * (1 + detune) * h * t + phase0 + h)
            x *= env * .65
        elif voice == "bass":
            x = (np.sin(TAU * f * t + phase0)
                 + .23 * np.sin(TAU * f * 2 * t + phase0)
                 + .07 * np.sin(TAU * f * 3 * t)) * env
        else:
            x = np.zeros_like(t)
            nh = {"strings": 9, "cello": 7, "brass": 10}[voice]
            for detune in ((-.0025, .0025) if voice == "strings" else (0,)):
                vibrato = .0017 * np.sin(TAU * 5.1 * t + phase0)
                ph = TAU * f * (1 + detune) * np.cumsum(1 + vibrato) / SR + phase0
                for h in range(1, nh + 1):
                    if h * f < SR * .4:
                        rolloff = 1.7 if voice == "strings" else 1.5
                        amp = h ** -rolloff * math.exp(-h * f / 6500)
                        if voice == "brass":
                            amp *= 1 + .4 * (h % 2 == 0)
                        x += amp * np.sin(h * ph) * np.exp(-t * h * .04)
            x *= env * (.53 if voice == "strings" else .8)
    else:
        noise = rng.standard_normal(len(t))
        if voice == "kick":
            ph = TAU * (43 * t + 47 * .032 * (1 - np.exp(-t / .032)))
            x = np.sin(ph) * np.exp(-t / .095) * (1 - np.exp(-t / .002))
        elif voice == "tom":
            base = 85 * 2 ** ((event["pitch"] - 45) / 12)
            ph = TAU * (base * t + 30 * .04 * (1 - np.exp(-t / .04)))
            x = (np.sin(ph) + .2 * np.sin(ph * 1.58)) * np.exp(-t / .15)
            x *= 1 - np.exp(-t / .002)
        elif voice == "wood":
            x = (np.sin(TAU * 640 * t) + .4 * np.sin(TAU * 974 * t))
            x *= np.exp(-t / .021) * (1 - np.exp(-t / .001))
        else:
            lo, hi = (1300, 9000) if voice in ("hat", "shaker") else (650, 7000)
            x = signal.sosfilt(signal.butter(2, [lo, hi], fs=SR,
                                           btype="bandpass", output="sos"), noise)
            decay = {"hat": .019, "shaker": .028, "snare": .075}[voice]
            x *= np.exp(-t / decay) * (1 - np.exp(-t / .001))
            if voice == "snare":
                x += .35 * np.sin(TAU * 185 * t) * np.exp(-t / .035)
        x *= np.clip((len(t) / SR - t) / .01, 0, 1)
    return (x * event["gain"]).astype(np.float32)


def wrapped_add(dest, src, start):
    start %= len(dest)
    first = min(len(src), len(dest) - start)
    dest[start:start + first] += src[:first]
    if first < len(src):
        dest[:len(src) - first] += src[first:]


def spatial_room(x, kind):
    """Circular room reflections: tails from the last bar precede the first bar."""
    wet = np.zeros_like(x)
    rng = np.random.default_rng(722)
    rt = {"forest": .95, "village": .6, "ruins": 2.8, "boss": 1.1, "night": 2.2}[kind]
    for k in range(40):
        delay = .031 + (k / 39) ** 1.3 * rt
        gain = .075 * math.exp(-delay * 3 / rt)
        # Filter periodic audio without an artificial filter startup transient.
        for ch in (0, 1):
            offset = round((delay + rng.uniform(0, .011)) * SR)
            source = x[:, ch if k % 3 else 1 - ch]
            wet[:, ch] += np.roll(source, offset) * gain * (-1 if k % 4 == 0 else 1)
    return x + wet


def vlq(n):
    out = [n & 127]
    while n >> 7:
        n >>= 7
        out.insert(0, (n & 127) | 128)
    return bytes(out)


def midi(score, path):
    """Type-1 MIDI with tempo, meter, track names, GM patch and pan messages."""
    tracks = []

    def chunk(events, end_tick):
        events.sort(key=lambda x: (x[0], x[1]))
        out, last = b"", 0
        for tick, _, data in events:
            out += vlq(tick - last) + data
            last = tick
        out += vlq(max(end_tick - last, 0)) + b"\xff\x2f\x00"
        return b"MTrk" + struct.pack(">I", len(out)) + out

    end = score["bars"] * score["beats_per_bar"] * PPQ
    us = round(60_000_000 / score["bpm"])
    title = f"CAT KINGDOM - {score['id']}".encode()
    sig = b"\x06\x03\x24\x08" if score["time_signature"] == "6/8" else b"\x04\x02\x18\x08"
    tracks.append(chunk([(0, 0, b"\xff\x03" + vlq(len(title)) + title),
                         (0, 0, b"\xff\x51\x03" + us.to_bytes(3, "big")),
                         (0, 0, b"\xff\x58\x04" + sig)], end))
    channel = 0
    for voice in dict.fromkeys(e["voice"] for e in score["events"]):
        ch = 9 if voice in DRUMS else channel
        if voice not in DRUMS:
            channel += 1
            if channel == 9:
                channel += 1
        name = voice.encode()
        ev = [(0, 0, b"\xff\x03" + vlq(len(name)) + name)]
        if voice not in DRUMS:
            ev += [(0, 0, bytes([0xC0 | ch, PROGRAMS[voice]])),
                   (0, 0, bytes([0xB0 | ch, 10, 64]))]
        voice_events = sorted((e for e in score["events"] if e["voice"] == voice),
                              key=lambda e: e["beat"])
        next_attack = {}
        note_events = []
        for e in reversed(voice_events):
            start = round(e["beat"] * PPQ)
            stop = min(end, round((e["beat"] + e["duration"]) * PPQ))
            pitch = DRUMS.get(voice, e["pitch"])
            # Standard MIDI cannot represent overlapping instances of one
            # pitch on one channel. Rearticulate it cleanly at its next attack.
            stop = min(stop, next_attack.get(pitch, end))
            next_attack[pitch] = start
            velocity = min(115, max(20, round(e["gain"] * 420)))
            note_events.append((start, 2, bytes([0x90 | ch, pitch, velocity])))
            note_events.append((stop, 1, bytes([0x80 | ch, pitch, 0])))
        ev.extend(note_events)
        tracks.append(chunk(ev, end))
    path.write_bytes(b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), PPQ) + b"".join(tracks))


def render(score):
    seconds_per_beat = 60 / score["bpm"]
    n = round(score["bars"] * score["beats_per_bar"] * seconds_per_beat * SR)
    mix = np.zeros((n, 2), np.float32)
    for i, e in enumerate(score["events"]):
        mono = synth(e, seconds_per_beat, i + 1701)
        pan = (e["pan"] + 1) * np.pi / 4
        stereo = mono[:, None] * np.array([np.cos(pan), np.sin(pan)], np.float32)
        wrapped_add(mix, stereo, round(e["beat"] * seconds_per_beat * SR))
    mix = spatial_room(mix, score["id"])
    # Periodic, zero-phase frequency shaping; no transient at t=0.
    freq = np.fft.rfftfreq(n, 1 / SR)
    hp = freq ** 2 / (freq ** 2 + 32 ** 2)
    lp = 1 / np.sqrt(1 + (freq / 10500) ** 6)
    for ch in (0, 1):
        spectrum = np.fft.rfft(mix[:, ch])
        mix[:, ch] = np.fft.irfft(spectrum * hp * lp, n=n)
    # Gentle saturation catches additive voice peaks, not a brickwall limiter.
    mix = np.tanh(mix * .9) / .9
    mix -= np.mean(mix, axis=0)
    return mix


def command(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True)


def build(kind):
    score = compose(kind)
    loops = ROOT / "loops"
    masters = ROOT / "masters"
    scores = ROOT / "source" / "scores"
    for folder in (loops, masters, scores):
        folder.mkdir(parents=True, exist_ok=True)
    (scores / f"{kind}.json").write_text(json.dumps(score, ensure_ascii=False, indent=2) + "\n")
    midi(score, scores / f"{kind}.mid")
    print(f"Rendering {kind}: {len(score['events'])} notes", flush=True)
    audio = render(score)
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / "raw.wav"
        wavfile.write(raw, SR, audio)
        measure = command("ffmpeg", "-hide_banner", "-nostats", "-i", str(raw),
                          "-af", "loudnorm=I=-19:TP=-1.5:LRA=11:print_format=json",
                          "-f", "null", "-").stderr
        data = json.loads(measure[measure.rfind("{"):])
        peak = np.max(np.abs(audio))
        # Static gain preserves exact cyclic waveform and score dynamics.
        gain_db = min(-19 - float(data["input_i"]), -1.8 - float(data["input_tp"]),
                      20 * np.log10(.81 / max(peak, 1e-9)))
        audio *= 10 ** (gain_db / 20)
        # Fixed-seed TPDF dither for the archival 16-bit PCM.
        rng = np.random.default_rng(391)
        audio += (rng.random(audio.shape, dtype=np.float32)
                  - rng.random(audio.shape, dtype=np.float32)) / 65536
        pcm = np.clip(np.round(audio * 32768), -32768, 32767).astype(np.int16)
        wavfile.write(raw, SR, pcm)
        master = masters / f"{kind}.flac"
        command("ffmpeg", "-y", "-v", "error", "-i", str(raw), "-compression_level", "8",
                "-metadata", f"title={score['title']}",
                "-metadata", "artist=CAT KINGDOM Original Score",
                "-metadata", "LOOPSTART=0", "-metadata", f"LOOPEND={len(audio)}",
                str(master))
        command("ffmpeg", "-y", "-v", "error", "-i", str(raw),
                "-c:a", "libvorbis", "-q:a", "7", "-ar", str(SR),
                "-metadata", f"title={score['title']}",
                "-metadata", "artist=CAT KINGDOM Original Score",
                "-metadata", "LOOPSTART=0", "-metadata", f"LOOPEND={len(audio)}",
                "-metadata", f"LOOPLENGTH={len(audio)}", str(loops / f"{kind}.ogg"))
    return {"id": kind, "title": score["title"], "bpm": score["bpm"], "key": score["key"],
            "time_signature": score["time_signature"], "bars": score["bars"],
            "frames": len(audio), "duration_seconds": round(len(audio) / SR, 6),
            "sample_rate": SR, "channels": 2, "loop_start": 0, "loop_end": len(audio),
            "measured_lufs": round(float(data["input_i"]) + gain_db, 2),
            "sample_peak_dbfs": round(20 * math.log10(np.max(np.abs(audio))), 2),
            "sha256_master": hashlib.sha256(master.read_bytes()).hexdigest()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", choices=list(TITLES))
    args = parser.parse_args()
    tracks = [build(k) for k in ([args.only] if args.only else TITLES)]
    if not args.only:
        (ROOT / "manifest.json").write_text(json.dumps(
            {"format_version": 1, "origin": "Original CAT KINGDOM composition and synthesis",
             "tracks": tracks}, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(tracks, ensure_ascii=False, indent=2), flush=True)


if __name__ == "__main__":
    main()
