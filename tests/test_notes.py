import json
from pathlib import Path
import tempfile
import unittest

from config.quickshell.desktop.modules.notes.prepare import prepare


class NotesTests(unittest.TestCase):
    def test_new_scratchpad(self):
        with tempfile.TemporaryDirectory() as root:
            folder = Path(root) / "private notes"
            prepare(folder)
            data = folder / "notes.json"
            self.assertEqual(json.loads(data.read_text()), [""])
            self.assertEqual(data.stat().st_mode & 0o077, 0)

    def test_import_once(self):
        with tempfile.TemporaryDirectory() as root:
            folder = Path(root)
            legacy = folder / "notes.txt"
            first = "A list\n• keep this"
            legacy.write_text(first)
            prepare(folder)
            data = folder / "notes.json"
            self.assertEqual(json.loads(data.read_text()), [first])
            pages = ["updated", "", "another note"]
            data.write_text(json.dumps(pages))
            prepare(folder)
            self.assertEqual(json.loads(data.read_text()), pages)
            self.assertEqual(legacy.read_text(), first)
