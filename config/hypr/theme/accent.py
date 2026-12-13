"""Per-wallpaper Matugen source colors, keyed by the original path, not its thumbnail."""
import argparse
import json
import subprocess
import sys

import sync


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("color", nargs="?", default="pick", help="pick, reset, or #RRGGBB")
    args = parser.parse_args()
    state = sync.CACHE / "last-wallpaper.json"
    current = json.loads(state.read_text())
    key = sync.identity(current)
    if not key:
        raise ValueError("No current skwd wallpaper")
    value = args.color
    if value == "pick":
        import fcntl
        from picker import Picker
        with (sync.HERE / "accent.py").open() as lock:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                return
            value = Picker(current).run()
        if not value:
            return
    if key != sync.identity(json.loads(state.read_text())):
        raise ValueError("Wallpaper changed during selection. Please try again.")
    if value == "reset":
        sync.change(sync.CONFIG, key, None)
        message = "Automatic colors restored"
    else:
        seed = sync.checked("#" + value.lstrip("#"))
        applied = sync.palette(sync.from_color(seed))["primary"]
        sync.change(sync.CONFIG, key, seed)
        message = "Accent " + applied + (" (adjusted for contrast)" if seed != applied else "")
    print(message)
    subprocess.run(["notify-send", "-a", "Wallpaper", "-t", "2600", message], check=False)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(error, file=sys.stderr)
        subprocess.run(["notify-send", "-a", "Wallpaper", "Could not change accent", str(error)], check=False)
        sys.exit(1)
