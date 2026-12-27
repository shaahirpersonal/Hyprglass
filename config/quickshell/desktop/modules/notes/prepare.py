"""Create the numbered notes file once, preserving the old scratchpad."""
import json
from pathlib import Path
import sys
import tempfile


def prepare(folder):
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    destination = folder / "notes.json"
    if destination.exists():
        return
    legacy = folder / "notes.txt"
    first = legacy.read_text(encoding="utf-8") if legacy.exists() else ""
    with tempfile.NamedTemporaryFile(dir=folder, mode="w", encoding="utf-8") as temp:
        json.dump([first], temp, ensure_ascii=False)
        temp.flush()
        try:
            destination.hardlink_to(temp.name)
        except FileExistsError:
            pass  # Another shell finished first.


if __name__ == "__main__":
    prepare(Path(sys.argv[1]))
