"""Technical regression checks for the five delivered music loops.

Writes verification.json; exits nonzero on a failed assertion. No audio device
required. These tests do NOT substitute for listening or a Windows playtest.
"""
import hashlib
import json
import math
import struct
import subprocess
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent


def run(*args):
    return subprocess.run(args, check=True, capture_output=True)


def decode(path):
    return np.frombuffer(run("ffmpeg", "-v", "error", "-i", str(path),
                             "-f", "f32le", "-acodec", "pcm_f32le", "-").stdout,
                         dtype="<f4").reshape(-1, 2)


def db(value):
    return 20 * math.log10(max(float(value), 1e-12))


def check_midi(path, expected_ticks):
    raw = path.read_bytes()
    assert raw[:4] == b"MThd"
    size, kind, count, ppq = struct.unpack(">IHHH", raw[4:14])
    assert (size, kind, ppq) == (6, 1, 960)
    offset = 14
    notes = 0
    for _ in range(count):
        assert raw[offset:offset + 4] == b"MTrk"
        length = int.from_bytes(raw[offset + 4:offset + 8], "big")
        end = offset + 8 + length
        pos = offset + 8
        tick = 0
        active = set()

        def vlq():
            nonlocal pos
            value = 0
            while True:
                byte = raw[pos]
                pos += 1
                value = (value << 7) | (byte & 127)
                if byte < 128:
                    return value

        while pos < end:
            tick += vlq()
            status = raw[pos]
            pos += 1
            if status == 255:
                meta = raw[pos]
                pos += 1
                n = vlq()
                pos += n
                if meta == 47:
                    assert tick == expected_ticks
            elif status & 0xF0 in (0x80, 0x90, 0xB0):
                pitch, _value = raw[pos:pos + 2]
                pos += 2
                if status & 0xF0 == 0x90:
                    # A repeated same-pitch attack must never steal an active note.
                    assert pitch not in active, (path, tick, pitch, "overlap")
                    active.add(pitch)
                    notes += 1
                elif status & 0xF0 == 0x80:
                    assert pitch in active
                    active.remove(pitch)
            elif status & 0xF0 == 0xC0:
                pos += 1
            else:
                raise AssertionError(f"Unexpected MIDI status {status}")
        assert not active
        assert pos == end
        offset = end
    assert offset == len(raw)
    return notes


def main():
    manifest = json.loads((ROOT / "manifest.json").read_text())
    assert len(manifest["tracks"]) == 5
    results = []
    for t in manifest["tracks"]:
        name = t["id"]
        master = ROOT / "masters" / f"{name}.flac"
        encoded = ROOT / "loops" / f"{name}.ogg"
        assert hashlib.sha256(master.read_bytes()).hexdigest() == t["sha256_master"]
        score = json.loads((ROOT / "source" / "scores" / f"{name}.json").read_text())
        n = t["frames"]
        midi_notes = check_midi(ROOT / "source" / "scores" / f"{name}.mid",
                                score["bars"] * score["beats_per_bar"] * 960)
        assert midi_notes == len(score["events"])
        reference = decode(master)
        lossy = decode(encoded)
        assert len(reference) == len(lossy) == n
        assert np.isfinite(reference).all() and np.isfinite(lossy).all()
        probe = json.loads(run("ffprobe", "-v", "error", "-show_streams",
                               "-of", "json", str(encoded)).stdout)["streams"][0]
        assert probe["codec_name"] == "vorbis"
        assert int(probe["sample_rate"]) == 44100
        assert probe["channels"] == 2
        assert int(probe["tags"]["LOOPSTART"]) == 0
        assert int(probe["tags"]["LOOPEND"]) == n
        assert int(probe["tags"]["LOOPLENGTH"]) == n
        metrics = {}
        for label, audio in (("master", reference), ("ogg", lossy)):
            peak = np.max(np.abs(audio))
            assert peak < .9
            assert np.max(np.abs(np.mean(audio, axis=0))) < 1e-4
            step = float(np.max(np.abs(audio[0] - audio[-1])))
            adjacent = np.abs(np.diff(audio, axis=0))
            p99 = float(np.quantile(adjacent, .99))
            # A joined edge must be no worse than an ordinary musical transient.
            assert step < max(.008, p99 * 2.5), (name, label, step, p99)
            hop = 4410
            blocks = audio[:n // hop * hop].reshape(-1, hop, 2)
            rms = np.sqrt(np.mean(blocks ** 2, axis=(1, 2)))
            assert db(np.min(rms)) > -65, (name, label, "silence")
            mid = (audio[:, 0] + audio[:, 1]) / 2
            side = (audio[:, 0] - audio[:, 1]) / 2
            width = float(np.sqrt(np.mean(side ** 2) / np.mean(mid ** 2)))
            assert .01 < width < 1
            metrics[label] = {"peak_dbfs": round(db(peak), 3),
                              "seam_step_dbfs": round(db(step), 3),
                              "derivative_p99_dbfs": round(db(p99), 3),
                              "quietest_100ms_dbfs": round(db(np.min(rms)), 3),
                              "stereo_side_mid_ratio": round(width, 4)}
        error = reference - lossy
        snr = db(np.sqrt(np.mean(reference ** 2) / np.mean(error ** 2)))
        assert snr > 25
        loud = run("ffmpeg", "-hide_banner", "-nostats", "-i", str(encoded),
                   "-af", "loudnorm=I=-19:TP=-1.5:LRA=11:print_format=json",
                   "-f", "null", "-").stderr.decode()
        loud = json.loads(loud[loud.rfind("{"):])
        assert abs(float(loud["input_i"]) + 19) < .5
        assert float(loud["input_tp"]) < -1.5
        results.append({"id": name, "frames": n, "midi_notes": midi_notes,
                        "lufs": float(loud["input_i"]),
                        "true_peak_dbtp": float(loud["input_tp"]),
                        "loudness_range_lu": float(loud["input_lra"]),
                        "ogg_snr_db": round(snr, 2), "metrics": metrics, "status": "PASS"})
        print(f"PASS {name}: {n} frames, {midi_notes} MIDI notes, seam checked", flush=True)
    report = {"status": "PASS", "checks": "PCM lengths, metadata, MIDI, levels, "
              "DC, silence, cyclic joins, stereo, Vorbis error, SHA256",
              "limitations": ["No perceptual listening test is performed by this script.",
                              "No Windows device or in-game music routing test."],
              "tracks": results}
    (ROOT / "verification.json").write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
