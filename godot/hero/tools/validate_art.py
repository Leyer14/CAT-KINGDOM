#!/usr/bin/env python3
"""Validate dimensions, alpha, distinct appearances and action silhouettes."""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    data = json.loads((ROOT / "manifest.json").read_text())
    reference = json.loads((ROOT / "source/cardinal_sha256.json").read_text())
    assert len(data["directions"]) == 8 and len(data["states"]) == 14
    checks = 1
    appearances = set()
    for key in data["appearances"]:
        image = Image.open(ROOT / (key + ".png")).convert("RGBA")
        assert image.size == (512, len(data["states"]) * len(data["directions"]) * 64), (key, image.size)
        assert set(image.getchannel("A").tobytes()) == {0, 255}, key
        appearances.add(hashlib.sha256(image.tobytes()).digest())
        checks += 2
        for state_index, state in enumerate(data["states"]):
            for direction in range(len(data["directions"])):
                hashes = set()
                for frame in range(8):
                    cell = image.crop((
                        frame * 64, (state_index * len(data["directions"]) + direction) * 64,
                        (frame + 1) * 64, (state_index * len(data["directions"]) + direction + 1) * 64,
                    ))
                    assert cell.getbbox(), (key, state, direction, frame, "empty")
                    bounds = cell.getbbox()
                    assert bounds[0] > 0 and bounds[1] > 0 and bounds[2] < 64 and bounds[3] < 64, (
                        key, state, direction, frame, "clipped", bounds
                    )
                    hashes.add(hashlib.sha256(cell.tobytes()).digest())
                    checks += 2
                assert len(hashes) >= (6 if state == "run" else 3), (key, state, direction, "not animated")
                checks += 1
        # Reassemble the old atlas layout. A frozen decoded-pixel digest
        # protects every original weapon, tool, roll and locomotion frame.
        legacy = hashlib.sha256()
        for state in range(13):
            for direction in range(4):
                y = (state * 8 + direction) * 64
                legacy.update(image.crop((0, y, 512, y + 64)).tobytes())
        assert legacy.hexdigest() == reference["sha256"][key], (key, "original cardinal pixels changed")
        checks += 1
        # Every direction is an actual distinct view, never a cardinal alias.
        for state_index, state in enumerate(data["states"]):
            rows = []
            for direction in range(8):
                y = (state_index * 8 + direction) * 64
                rows.append(image.crop((0, y, 512, y + 64)).tobytes())
            assert len(set(rows)) == 8, (key, state, "duplicate directions")
            checks += 1
        walk_index = list(data["states"]).index("walk")
        run_index = list(data["states"]).index("run")
        for direction in range(8):
            for frame in range(8):
                def cell(index):
                    y = (index * 8 + direction) * 64
                    return image.crop((frame * 64, y, (frame + 1) * 64, y + 64)).tobytes()
                assert cell(walk_index) != cell(run_index), (key, direction, frame, "run reuses walk")
                checks += 1
    assert len(appearances) == 5, "duplicate looks"
    assert hashlib.sha256((ROOT / "source/cats.webp").read_bytes()).hexdigest() == data["source_sha256"]
    print(f"ART RESULT: {checks + 2} checks; 5 distinct looks, 4480 nonempty unclipped frames; binary alpha; 2080 original cardinal frames unchanged.")


if __name__ == "__main__":
    main()
