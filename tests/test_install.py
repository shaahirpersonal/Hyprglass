"""Run from the project root with python3 -B -m unittest discover -s tests."""
from pathlib import Path
import os
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import installer


class InstallTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="test home ")
        self.addCleanup(directory.cleanup)
        self.home = Path(directory.name)
        self.config = self.home / ".config"
        self.env = dict(os.environ, HOME=str(self.home), XDG_CONFIG_HOME=str(self.config),
                        XDG_STATE_HOME=str(self.home / "state"))

    def cli(self, *args, success=True):
        result = subprocess.run(["bash", "install.sh", "--no-packages", "--yes", *args],
                                text=True, capture_output=True, env=self.env)
        self.assertEqual(result.returncode == 0, success, result.stderr + result.stdout)
        return result.stdout + result.stderr

    def test_preview(self):
        self.cli("--dry-run")
        self.assertEqual(list(self.home.iterdir()), [])

    def test_install_restore(self):
        old = self.config / "hypr/hyprland.lua"
        old.parent.mkdir(parents=True)
        old.write_text("old config")
        old.chmod(0o600)
        extra = old.with_name("personal.conf")
        extra.write_text("untouched")
        gtk = self.config / "gtk-3.0/gtk.css"
        gtk.parent.mkdir()
        gtk.write_text("/* existing css */")
        selector = self.config / "skwd-wall-v2/config.json"
        selector.parent.mkdir()
        selector.write_text("{}")
        flags = ("--scale", "1.25", "--toolkits")
        self.cli(*flags)
        self.assertIn('scale = "1.25"', old.read_text())
        self.assertTrue(os.access(self.config / "waybar/start", os.X_OK))
        self.assertIn("existing css", gtk.read_text())
        self.assertEqual(selector.read_text(), "{}")
        self.assertIn("0 file changes", self.cli(*flags))
        backup, = (self.home / "state/hyprglass").iterdir()
        self.cli("--restore", backup.name)
        self.assertEqual(old.read_text(), "old config")
        self.assertEqual(old.stat().st_mode & 0o777, 0o600)
        self.assertEqual(gtk.read_text(), "/* existing css */")
        self.assertEqual(extra.read_text(), "untouched")
        self.assertFalse((self.config / "waybar/start").exists())

    def test_symlinks(self):
        self.config.mkdir()
        (self.config / "waybar").symlink_to(self.home)
        self.assertIn("Symlink", self.cli("--dry-run", success=False))
        self.assertFalse((self.home / "start").exists())

    def test_failure_rolls_back(self):
        self.config.mkdir()
        first = self.config / "first"
        first.write_bytes(b"old")
        original = installer.write
        def fail(path, value):
            if path == self.config / "second":
                raise OSError("simulated disk error")
            original(path, value)
        with patch.multiple(installer, CONFIG=self.config, BACKUPS=self.home / "backups", write=fail):
            with self.assertRaisesRegex(OSError, "disk error"):
                installer.apply({"first": (installer.current(first), (b"new", 0o644)),
                                 "second": (None, (b"test", 0o644))})
        self.assertEqual(first.read_bytes(), b"old")

    def test_no_laptop_hardware(self):
        bar = {"network": {}, "network#wifi": {}, "battery": {}, "modules-right": ["battery"]}
        installer.devices(bar, self.home)
        self.assertNotIn("battery", bar["modules-right"])
