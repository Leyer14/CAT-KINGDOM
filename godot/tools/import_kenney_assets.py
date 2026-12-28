#!/usr/bin/env python3
"""Import the verified Kenney CC0 Roguelike/RPG pack into the Godot project."""
from __future__ import annotations
import argparse, base64, json, shutil, struct, zipfile, zlib
from pathlib import Path
import xml.etree.ElementTree as ET

def convert_tmx(source: Path, destination: Path) -> None:
    root = ET.parse(source).getroot()
    width, height = int(root.attrib["width"]), int(root.attrib["height"])
    tileset = root.find("tileset")
    image = tileset.find("image")
    tile_size = int(root.attrib.get("tilewidth", "16"))
    image_path = Path(image.attrib["source"])
    # Pack atlas has 16px cells and one pixel of separation.
    atlas_columns = (int(image.attrib["width"]) + 1) // 17
    layers = []
    for layer in root.findall("layer"):
        data_node = layer.find("data")
        raw = zlib.decompress(base64.b64decode(data_node.text.strip()))
        gids = struct.unpack("<" + "I" * (len(raw) // 4), raw)
        layers.append({"name": layer.attrib["name"], "data": [int(gid & 0x1FFFFFFF) for gid in gids]})
    payload = {"width": width, "height": height, "tile_size": tile_size,
               "atlas_columns": atlas_columns, "layers": layers}
    destination.write_text(json.dumps(payload, separators=(",", ":")), encoding="utf-8")

def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("archive", type=Path)
    ap.add_argument("--output", type=Path, required=True)
    args = ap.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    temp = args.output / "_extract"
    if temp.exists():
        shutil.rmtree(temp)
    temp.mkdir()
    with zipfile.ZipFile(args.archive) as zf:
        zf.extractall(temp)
    files = [
        ("Spritesheet/roguelikeSheet_transparent.png", "roguelikeSheet_transparent.png"),
        ("Spritesheet/roguelikeSheet_magenta.png", "roguelikeSheet_magenta.png"),
        ("Spritesheet/spritesheetInfo.txt", "spritesheetInfo.txt"),
        ("License.txt", "License.txt"),
        ("Preview.png", "Preview.png"),
        ("Map/sample_map.tmx", "sample_map.tmx"),
        ("Map/sample_indoor.tmx", "sample_indoor.tmx"),
    ]
    for src, dst in files:
        shutil.copy2(temp / src, args.output / dst)
    convert_tmx(temp / "Map/sample_map.tmx", args.output / "sample_map.json")
    convert_tmx(temp / "Map/sample_indoor.tmx", args.output / "sample_indoor.json")
    shutil.rmtree(temp)
    print("Imported Kenney pack: atlas, CC0 license, 2 Tiled maps and Godot-ready JSON.")
if __name__ == "__main__":
    main()
