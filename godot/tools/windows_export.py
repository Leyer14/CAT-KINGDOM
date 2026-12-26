#!/usr/bin/env python3
"""Build the Windows x64 development snapshot using Godot 4.4.1 (stdlib only)."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile

VERSION = "4.4.1"
TEMPLATE_VERSION = "4.4.1.stable"
PRESET = "Windows Desktop x64"
PROJECT = Path(__file__).resolve().parents[1]
ROOT = PROJECT.parent
ERROR = re.compile(r"SCRIPT ERROR|Parse Error|Compile Error|ERROR:|\b(?:TEST|WORLD|RUINS|INPUT) FAILED")
TEMPLATES = tuple(
    f"windows_{mode}_x86_64{suffix}.exe"
    for mode in ("debug", "release") for suffix in ("", "_console")
)
TEMPLATE_ARCHIVE = "Godot_v4.4.1-stable_export_templates.tpz"
TEMPLATE_SHA512 = (
    "8f461c7d6e91a0fbabfc95b1e4ca70ff1732c6f2920956a16b086ec2a85b5f7e"
    "238baf4dbce60dcc5630fae3bcb9a1fa2ae2027b92cb495c02d082705715e441"
)


def template_directory() -> Path:
    """Godot's standard template path, respecting the caller's environment."""
    if sys.platform == "win32":
        data = Path(os.environ.get("APPDATA", Path.home() / "AppData/Roaming")) / "Godot"
    elif sys.platform == "darwin":
        data = Path.home() / "Library/Application Support/Godot"
    else:
        data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    return data / "export_templates" / TEMPLATE_VERSION


def digest(path: Path, algorithm: str = "sha256") -> str:
    result = hashlib.new(algorithm)
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest()


def install_templates(archive: Path, destination: Path) -> None:
    if digest(archive, "sha512") != TEMPLATE_SHA512:
        raise ValueError("Template SHA512 mismatch. Download the official 4.4.1 stable .tpz again.")
    with zipfile.ZipFile(archive) as source:
        # Explicit names only: do not extract Android, other CPUs or archive paths.
        for name in TEMPLATES:
            member = source.getinfo("templates/" + name)
            destination.mkdir(parents=True, exist_ok=True)
            with source.open(member) as src, (destination / name).open("wb") as dst:
                shutil.copyfileobj(src, dst)
    print(f"OK: four verified Windows x64 templates installed in {destination}")


def inspect_exe(path: Path) -> dict:
    """Reject missing, non-PE, wrong-CPU or non-self-contained exports."""
    with path.open("rb") as exe:
        if exe.read(2) != b"MZ":
            raise ValueError(f"Not a Windows executable: {path}")
        exe.seek(0x3C)
        pe_offset = struct.unpack("<I", exe.read(4))[0]
        exe.seek(pe_offset)
        signature, machine = struct.unpack("<4sH", exe.read(6))
        if signature != b"PE\0\0" or machine != 0x8664:
            raise ValueError("Expected Windows PE AMD64 (x86_64), not another architecture.")
        exe.seek(-12, 2)
        pack_size, magic = struct.unpack("<Q4s", exe.read(12))
        if magic != b"GDPC" or not 0 < pack_size < path.stat().st_size - 12:
            raise ValueError("Embedded Godot PCK missing or invalid.")
    return {"architecture": "x86_64", "embedded_pck_bytes": pack_size}


def run(command: list[str], log: Path, env: dict | None = None) -> str:
    result = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, encoding="utf-8", errors="replace", env=env,
                            timeout=300, cwd=ROOT)
    log.write_text(result.stdout, encoding="utf-8")
    if result.returncode or ERROR.search(result.stdout):
        raise RuntimeError(f"Command failed ({result.returncode}); inspect {log}\n"
                           + result.stdout[-3000:])
    print(f"OK: {log.name}")
    return result.stdout


def isolated_environment(home: Path) -> dict:
    env = os.environ.copy()
    for variable, folder in {
        "HOME": home, "USERPROFILE": home, "APPDATA": home / "AppData/Roaming",
        "LOCALAPPDATA": home / "AppData/Local", "XDG_DATA_HOME": home / "data",
        "XDG_CONFIG_HOME": home / "config", "XDG_CACHE_HOME": home / "cache",
    }.items():
        folder.mkdir(parents=True, exist_ok=True)
        env[variable] = str(folder)
    return env


def preflight(godot: str, mode: str, logs: Path) -> str:
    executable = shutil.which(godot)
    if not executable:
        raise ValueError("Godot not found. Install 4.4.1 stable and pass --godot /path/to/editor.")
    version = run([executable, "--version"], logs / "version.log").strip()
    if not version.startswith(VERSION + ".stable.") or ".mono." in version:
        raise ValueError(f"Expected standard Godot 4.4.1 stable, found {version!r}.")
    expected = template_directory() / f"windows_{mode}_x86_64.exe"
    if not expected.is_file():
        raise ValueError(f"Missing {expected}. Install matching templates in Godot's template "
                         "manager, or run this script's install-templates command.")
    if mode == "debug" and not expected.with_name(expected.stem + "_console.exe").is_file():
        raise ValueError("Debug console template missing. Reinstall matching export templates.")
    config = (PROJECT / "export_presets.cfg").read_text(encoding="utf-8")
    if f'name="{PRESET}"' not in config or 'binary_format/architecture="x86_64"' not in config:
        raise ValueError("Windows x64 preset missing. Restore godot/export_presets.cfg.")
    print(f"OK: {version}; {mode} templates; {PRESET}")
    return executable


def source_state() -> dict:
    try:
        commit = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
        dirty = bool(subprocess.check_output(["git", "status", "--porcelain"],
                                            cwd=ROOT, text=True).strip())
        return {"commit": commit, "dirty": dirty}
    except (OSError, subprocess.CalledProcessError):
        return {"commit": None, "dirty": None}


def package(output: Path, mode: str, verification: dict, tested: bool) -> Path:
    executable = output / "CAT-KINGDOM.exe"
    licenses = output / "LICENSES"
    licenses.mkdir()
    for asset_root, prefix in ((PROJECT / "assets", Path()),
                               (PROJECT / "pack/assets", Path("pack")),
                               (PROJECT / "hero", Path("hero")),
                               (PROJECT / "farm", Path("farm")),
                               (PROJECT / "bog", Path("bog"))):
        for source in sorted(asset_root.rglob("*")):
            relative = source.relative_to(asset_root)
            if any(relative.is_relative_to(Path("audio/music") / directory)
                   for directory in ("masters", "source")):
                continue
            if source.is_file() and (source.suffix.lower() == ".txt" or source.name in ("ASSET_SOURCES.md", "README.md")):
                target = licenses / prefix / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source, target)
    (output / "README-WINDOWS.txt").write_text(
        "CAT KINGDOM — development snapshot, not a finished release.\n"
        "Target: Windows 10/11 x64; OpenGL 3.3 compatible graphics driver.\n"
        "Extract the entire ZIP, then run CAT-KINGDOM.exe. No Godot install is needed.\n"
        "WASD/arrows: move; left mouse/F: attack; right mouse/E: interact;\n"
        "Space: dodge; R: berry; I: inventory; J: quests; C: appearance; H: farm;\n"
        "G: loot; 1-4: weapons; U: upgrade; Esc: pause; F5/F9: save/load.\n"
        "Saves: %APPDATA%\\Godot\\app_userdata\\CAT KINGDOM\\cat_kingdom.save\n"
        "Unsigned development EXE; native Windows playtesting is still required.\n"
        "Engine: Godot 4.4.1, MIT license https://godotengine.org/license/\n"
        "Third-party art/audio notices are in LICENSES; see ASSET_SOURCES.md.\n",
        encoding="utf-8",
    )
    payload = [p for p in sorted(output.rglob("*")) if p.is_file() and "logs" not in p.relative_to(output).parts]
    manifest = {
        "project": "CAT KINGDOM", "engine": TEMPLATE_VERSION, "target": "windows-x86_64",
        "mode": mode, "source": source_state(), "linux_or_host_gameplay_suites_passed": tested,
        "native_windows_playtest": "not established by this build",
        "exe": verification,
        "files": {p.relative_to(output).as_posix(): {"sha256": digest(p), "bytes": p.stat().st_size}
                  for p in payload},
    }
    info = output / "build-info.json"
    info.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    archive = output / f"CAT-KINGDOM-windows-x86_64-{mode}.zip"
    with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for path in [*payload, info]:
            # Stable ZIP metadata; no claim that Godot's own EXE is byte-reproducible.
            entry = zipfile.ZipInfo(path.relative_to(output).as_posix(), (1980, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            bundle.writestr(entry, path.read_bytes())
    print(f"EXE SHA256: {digest(executable)}")
    print(f"ZIP: {archive}\nZIP SHA256: {digest(archive)}")
    return archive


def gameplay_suites() -> list[str]:
    suites = sorted(path.relative_to(PROJECT).as_posix()
                    for folder in ('tests', 'hero', 'bog/tests')
                    for path in (PROJECT / folder).glob('*_test.gd'))
    missing = {'tests/smoke_test.gd', 'tests/world_test.gd', 'tests/ruins_test.gd',
               'tests/input_test.gd', 'tests/farm_test.gd',
               'tests/farm_campaign_test.gd', 'tests/homestead_test.gd', 'hero/hero_test.gd',
               'tests/crossroads_test.gd', 'tests/desktop_hud_test.gd',
               'bog/tests/bog_shrine_test.gd'}.difference(suites)
    if missing:
        raise ValueError('Missing required suites: ' + ', '.join(sorted(missing)))
    return suites


def build(args: argparse.Namespace) -> None:
    output = args.output.resolve() / args.mode
    # Never silently delete or package a stale EXE from a previous failed build.
    if output.exists():
        if not args.clean:
            raise ValueError(f"{output} already exists. Choose --output elsewhere or pass --clean.")
        allowed_root = ROOT / "build/windows-x86_64"
        if not output.is_relative_to(allowed_root):
            raise ValueError("--clean is restricted to build/windows-x86_64; remove custom output yourself.")
        shutil.rmtree(output)
    output.mkdir(parents=True)
    logs = output / "logs"
    logs.mkdir()
    godot = preflight(args.godot, args.mode, logs)
    if args.check:
        print("Preconditions passed. Check-only: no import, tests, export or package performed.")
        return
    base = [godot, "--headless", "--path", str(PROJECT)]
    run([*base, "--import"], logs / "import.log")
    if not args.skip_tests:
        with tempfile.TemporaryDirectory(prefix="cat-kingdom-test-") as folder:
            env = isolated_environment(Path(folder))
            for script in sorted(PROJECT.rglob("*.gd")):
                if ".godot" in script.parts:
                    continue
                run([*base, "--check-only", "--script", "res://" + script.relative_to(PROJECT).as_posix()],
                    logs / ("parse-" + script.stem + ".log"), env)
            for suite in gameplay_suites():
                run([*base, "--script", f"res://{suite}"], logs / (Path(suite).stem + ".log"), env)
            for exit_mode in ("menu", "window"):
                run([*base, "--script", "res://tools/launch_check.gd", "--", exit_mode], logs / f"launch-{exit_mode}.log", env)
    exe = output / "CAT-KINGDOM.exe"
    run([*base, "--export-" + args.mode, PRESET, str(exe)], logs / "export.log")
    verification = inspect_exe(exe)
    package(output, args.mode, verification, not args.skip_tests)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    install = commands.add_parser("install-templates", help="Verify official .tpz; install Windows x64 only")
    install.add_argument("archive", type=Path)
    install.add_argument("--destination", type=Path, default=template_directory())
    export = commands.add_parser("build", help="Preflight, tests, self-contained EXE and ZIP")
    export.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    export.add_argument("--mode", choices=("debug", "release"), default="release")
    export.add_argument("--output", type=Path, default=ROOT / "build/windows-x86_64")
    export.add_argument("--check", action="store_true", help="Only check prerequisites")
    export.add_argument("--clean", action="store_true", help="Replace the default output directory for this mode")
    export.add_argument("--skip-tests", action="store_true", help="Explicitly export without gameplay verification")
    args = parser.parse_args()
    try:
        if args.command == "install-templates":
            install_templates(args.archive, args.destination)
        else:
            build(args)
        return 0
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile, KeyError,
            subprocess.SubprocessError, struct.error) as error:
        print(f"BUILD FAILED: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
