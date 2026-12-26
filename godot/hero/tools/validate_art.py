#!/usr/bin/env python3
"""Validate dimensions, alpha, distinct appearances and action silhouettes."""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def main():
    data = json.loads((ROOT / "manifest.json").read_text())
    checks = 0
    appearances = set()
    for key in data["appearances"]:
        image = Image.open(ROOT / (key + ".png")).convert("RGBA")
        assert image.size == (512, 3328), (key, image.size)
        assert set(image.getchannel("A").tobytes()) == {0, 255}, key
        appearances.add(hashlib.sha256(image.tobytes()).digest())
        checks += 2
        for state_index, state in enumerate(data["states"]):
            for direction in range(4):
                hashes = set()
                for frame in range(8):
                    cell = image.crop((
                        frame * 64, (state_index * 4 + direction) * 64,
                        (frame + 1) * 64, (state_index * 4 + direction + 1) * 64,
                    ))
                    assert cell.getbbox(), (key, state, direction, frame, "empty")
                    bounds = cell.getbbox()
                    assert bounds[0] > 0 and bounds[1] > 0 and bounds[2] < 64 and bounds[3] < 64, (
                        key, state, direction, frame, "clipped", bounds
                    )
                    hashes.add(hashlib.sha256(cell.tobytes()).digest())
                    checks += 2
                assert len(hashes) >= 3, (key, state, direction, "not animated")
                checks += 1
    assert len(appearances) == 5, "duplicate looks"
    assert hashlib.sha256((ROOT / "source/cats.webp").read_bytes()).hexdigest() == data["source_sha256"]
    print(f"ART RESULT: {checks + 2} checks; 5 distinct looks, 2080 nonempty unclipped frames; binary alpha.")


if __name__ == "__main__":
    main()
