import configparser
import json
from pathlib import Path
from subprocess import Popen
import sys
from tempfile import TemporaryDirectory
import time
import unittest

import sync


class ThemeTest(unittest.TestCase):
    def test_wallpaper_overrides(self):
        with TemporaryDirectory() as directory:
            cache = Path(directory)
            root = cache / "config"
            state = cache / "last-wallpaper.json"
            key = "/a/example.png"
            state.write_text(json.dumps({"path": key, "thumb": "/tmp/preview.jpg"}))
            automatic = sync.from_color("#aaddff")
            automatic["image"] = "/b/example.png"
            (cache / "scheme.json").write_text(json.dumps(automatic))
            sync.change(root, key, "#ffeaaa")
            self.assertEqual(sync.palette(sync.source(cache, root))["primary"], "#ffeaaa")
            state.write_text(json.dumps({"path": "/b/example.png"}))
            self.assertEqual(sync.source(cache, root), automatic)
            state.write_text(json.dumps({"path": key, "thumb": "/tmp/changed.jpg"}))
            self.assertEqual(sync.palette(sync.source(cache, root))["primary"], "#ffeaaa")
            automatic["image"] = key
            (cache / "scheme.json").write_text(json.dumps(automatic))
            sync.change(root, key, None)
            self.assertEqual(sync.source(cache, root), automatic)
            self.assertEqual(sync.overrides(root), {})
            with self.assertRaises(ValueError):
                sync.change(root, key, "bad color")

    def test_wallpaper_updates(self):
        with TemporaryDirectory() as directory:
            cache = Path(directory)
            root = cache / "config"
            output = root / "hypr/theme/palette.json"
            scheme = cache / "scheme.json"
            state = cache / "last-wallpaper.json"
            watcher = Popen([sys.executable, str(sync.HERE / "sync.py"), "--watch",
                             "--cache", cache, "--root", root])
            try:
                accents = []
                for rgb in ((12, 30, 70), (255, 240, 178)):
                    image = cache / f"wall-{rgb[0]}.ppm"
                    image.write_bytes(b"P6\n16 16\n255\n" + bytes(rgb) * 256)
                    data = sync.fallback(image)
                    expected = sync.palette(data)
                    state.write_text(json.dumps(dict(path=str(image))))
                    temp = cache / "tmp"
                    temp.write_text(json.dumps(data))
                    temp.replace(scheme)
                    for _ in range(60):
                        if output.exists() and json.loads(output.read_text()) == expected:
                            break
                        time.sleep(.1)
                    self.assertEqual(json.loads(output.read_text()), expected)
                    accents.append(expected["primary"])
                    for name, text in sync.render(data).items():
                        self.assertEqual((root / name).read_text(), text)
                    for file in ["gtk.css", "gtk4.css"]:
                        css = (output.parent / file).read_text()
                        self.assertIn("@define-color accent_bg_color " + expected["primary"] + ";", css)
                        self.assertIn("@define-color window_bg_color " + expected["surface"] + ";", css)
                    self.assertIn("--accent-bg-color", (output.parent / "gtk4.css").read_text())
                    qt = configparser.ConfigParser()
                    qt.read(output.parent / "desktop.colors")
                    self.assertEqual(qt["Colors:Window"]["BackgroundNormal"], expected["surface"])
                    self.assertEqual(qt["Colors:Selection"]["BackgroundNormal"], expected["primary"])
                    self.assertEqual(qt["Colors:Selection"]["ForegroundNormal"], expected["on_primary"])
                    self.assertFalse(sync.publish(sync.render(data), root))
                self.assertNotEqual(*accents)
                for value in ("#99ddff", None):
                    sync.change(root, str(image), value)
                    for _ in range(35):
                        if json.loads(output.read_text())["primary"] == (value or expected["primary"]):
                            break
                        time.sleep(.1)
                    self.assertEqual(json.loads(output.read_text())["primary"], value or expected["primary"])
                before = output.stat().st_mtime_ns
                scheme.write_text("{")
                time.sleep(1.2)
                self.assertIsNone(watcher.poll())
                self.assertEqual(before, output.stat().st_mtime_ns)
                data["colors"]["on_surface"] = data["colors"]["surface"]
                with self.assertRaises(ValueError):
                    sync.render(data)
                scheme.unlink()
                self.assertEqual(sync.palette(sync.source(cache)), expected)
            finally:
                watcher.terminate()
                watcher.wait(timeout=4)


if __name__ == "__main__":
    unittest.main()
