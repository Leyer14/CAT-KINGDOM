"""Fast stdlib-only tests: python -m unittest discover -s godot/tools -p 'test_windows_export.py'."""
import argparse
import json
import os
from pathlib import Path
import struct
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import windows_export as export


class WindowsExportTests(unittest.TestCase):
    def test_new_gameplay_suites_are_included_and_required_ones_cannot_disappear(self):
        with tempfile.TemporaryDirectory() as folder:
            tests = Path(folder) / 'tests'
            tests.mkdir()
            for name in ['smoke', 'world', 'ruins', 'input', 'av', 'farm', 'farm_campaign', 'homestead']:
                (tests / f'{name}_test.gd').touch()
            (tests / 'fixtures.gd').touch()
            (Path(folder) / 'hero').mkdir()
            (Path(folder) / 'hero/hero_test.gd').touch()
            (Path(folder) / 'villagers').mkdir()
            for name in ['ledger', 'package', 'village']:
                (Path(folder) / f'villagers/{name}_test.gd').touch()
            with patch.object(export, 'PROJECT', Path(folder)):
                self.assertEqual(export.gameplay_suites(),
                                 ['hero/hero_test.gd', 'tests/av_test.gd', 'tests/farm_campaign_test.gd',
                                  'tests/farm_test.gd', 'tests/homestead_test.gd', 'tests/input_test.gd', 'tests/ruins_test.gd',
                                  'tests/smoke_test.gd', 'tests/world_test.gd',
                                  'villagers/ledger_test.gd',
                                  'villagers/village_test.gd'])
                (tests / 'world_test.gd').unlink()
                with self.assertRaisesRegex(ValueError, 'world_test'):
                    export.gameplay_suites()

    def test_accepts_amd64_embedded_pack(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "game.exe"
            data = bytearray(256)
            data[:2] = b"MZ"
            struct.pack_into("<I", data, 0x3C, 128)
            struct.pack_into("<4sH", data, 128, b"PE\0\0", 0x8664)
            data.extend(struct.pack("<Q4s", 32, b"GDPC"))
            path.write_bytes(data)
            self.assertEqual(export.inspect_exe(path)["architecture"], "x86_64")
            data[132:134] = struct.pack("<H", 0xAA64)
            path.write_bytes(data)
            with self.assertRaisesRegex(ValueError, "architecture"):
                export.inspect_exe(path)
            data[132:134] = struct.pack("<H", 0x8664)
            data[-4:] = b"NONE"
            path.write_bytes(data)
            with self.assertRaisesRegex(ValueError, "PCK"):
                export.inspect_exe(path)

    def test_rejects_unverified_template_archive(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "bad.tpz"
            path.write_bytes(b"not an official download")
            with self.assertRaisesRegex(ValueError, "SHA512"):
                export.install_templates(path, Path(folder) / "templates")
            self.assertFalse((Path(folder) / "templates").exists())

    def test_installer_extracts_only_four_known_files(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            archive = root / "templates.tpz"
            with zipfile.ZipFile(archive, "w") as source:
                for name in export.TEMPLATES:
                    source.writestr("templates/" + name, b"MZ test")
                source.writestr("../escape", b"no")
                source.writestr("templates/android_debug.apk", b"no")
            with patch.object(export, "TEMPLATE_SHA512", export.digest(archive, "sha512")):
                export.install_templates(archive, root / "destination")
            self.assertEqual(set(p.name for p in (root / "destination").iterdir()), set(export.TEMPLATES))
            self.assertFalse((root / "escape").exists())

    def test_logs_reject_error_even_with_zero_exit_code(self):
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(export.subprocess, "run") as run:
                run.return_value.returncode = 0
                run.return_value.stdout = "SCRIPT ERROR: broken runtime\n"
                with self.assertRaises(RuntimeError):
                    export.run(["fake"], Path(folder) / "log")
            self.assertIn("SCRIPT ERROR", (Path(folder) / "log").read_text())

    def test_missing_engine_has_actionable_error(self):
        with tempfile.TemporaryDirectory() as folder:
            with patch.object(export.shutil, "which", return_value=None):
                with self.assertRaisesRegex(ValueError, "--godot"):
                    export.preflight("missing", "release", Path(folder))

    def test_build_probes_both_graceful_exit_controls(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            project = root / "godot"
            (project / "scripts").mkdir(parents=True)
            (project / "scripts/main.gd").touch()
            args = argparse.Namespace(output=root / "out", mode="release",
                                      clean=False, godot="fake", check=False,
                                      skip_tests=False)
            with patch.object(export, "PROJECT", project), \
                 patch.object(export, "preflight", return_value="fake"), \
                 patch.object(export, "gameplay_suites", return_value=["tests/smoke_test.gd"]), \
                 patch.object(export, "inspect_exe", return_value={}), \
                 patch.object(export, "package"), \
                 patch.object(export, "run") as run:
                export.build(args)
            commands = [call.args[0] for call in run.call_args_list]
            for mode in ("menu", "window"):
                self.assertIn(["fake", "--headless", "--path", str(project),
                               "--script", "res://tools/launch_check.gd",
                               "--", mode], commands)
            self.assertFalse(any("--quit-after" in cmd for cmd in commands if "launch_check.gd" in cmd))
            self.assertTrue(any("res://tests/smoke_test.gd" in cmd for cmd in commands))
            self.assertTrue(any(cmd[1:] == ["--headless", "--verbose", "--script", "res://tools/launch_check.gd", "--", "menu"] for cmd in commands))

    def test_linux_template_path_respects_xdg(self):
        with patch.object(export.sys, "platform", "linux"):
            with patch.dict(os.environ, {"XDG_DATA_HOME": "/tmp/custom"}):
                self.assertEqual(export.template_directory(),
                                 Path("/tmp/custom/godot/export_templates/4.4.1.stable"))

    def test_clean_cannot_delete_custom_directory(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            (root / "release").mkdir()
            sentinel = root / "release/keep"
            sentinel.write_text("keep")
            args = argparse.Namespace(output=root, mode="release", clean=True)
            with self.assertRaisesRegex(ValueError, "restricted"):
                export.build(args)
            self.assertTrue(sentinel.exists())

    def test_package_contains_licenses_hashes_and_no_logs(self):
        with tempfile.TemporaryDirectory() as folder:
            output = Path(folder)
            (output / "CAT-KINGDOM.exe").write_bytes(b"fixture")
            (output / "logs").mkdir()
            (output / "logs/private.log").write_text("not shipped")
            archive = export.package(output, "release", {"architecture": "x86_64"}, False)
            with zipfile.ZipFile(archive) as bundle:
                names = bundle.namelist()
                self.assertIn("CAT-KINGDOM.exe", names)
                self.assertTrue(any(name.startswith("LICENSES/") for name in names))
                self.assertEqual(bundle.read("LICENSES/pack/Tiny5-OFL.txt"),
                                 (export.PROJECT / "pack/assets/Tiny5-OFL.txt").read_bytes())
                self.assertIn("LICENSES/pack/Tiny5-OFL.txt", json.loads(bundle.read("build-info.json"))["files"])
                self.assertFalse(any(name.startswith("logs/") for name in names))
                manifest = json.loads(bundle.read("build-info.json"))
                self.assertFalse(manifest["linux_or_host_gameplay_suites_passed"])
                self.assertEqual(manifest["files"]["CAT-KINGDOM.exe"]["sha256"],
                                 export.digest(output / "CAT-KINGDOM.exe"))

    def test_package_never_copies_music_authoring_text(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            project = root / "project"
            for name in ("audio/music/source/score.txt", "audio/music/masters/master.txt",
                         "audio/music/LICENSE.txt"):
                source = project / "assets" / name
                source.parent.mkdir(parents=True, exist_ok=True)
                source.write_text("fixture")
            output = root / "output"
            output.mkdir()
            (output / "CAT-KINGDOM.exe").write_bytes(b"fixture")
            with patch.object(export, "PROJECT", project):
                archive = export.package(output, "release", {}, False)
            with zipfile.ZipFile(archive) as bundle:
                names = bundle.namelist()
                self.assertIn("LICENSES/audio/music/LICENSE.txt", names)
                self.assertFalse(any("/source/" in name or "/masters/" in name for name in names))

    def test_preset_filters_keep_runtime_data_not_music_sources(self):
        text = (export.PROJECT / "export_presets.cfg").read_text()
        self.assertIn("assets/enemies/*.json", text)
        self.assertIn("assets/biomes/*.json", text)
        self.assertIn("assets/audio/music/masters/*", text)
        self.assertIn("assets/audio/music/source/*", text)
        self.assertIn('binary_format/embed_pck=true', text)
        self.assertNotIn('platform="Android"', text)


if __name__ == "__main__":
    unittest.main()
