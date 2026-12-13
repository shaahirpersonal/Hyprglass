#!/usr/bin/python3
"""Follow skwd-wall-v2's Matugen output. Render only the dark color roles."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import toolkits

HERE = Path(__file__).resolve().parent
CONFIG = HERE.parent.parent
CACHE = Path(os.getenv("XDG_CACHE_HOME", Path.home() / ".cache")) / "skwd-wall-v2"
ROLES = """background surface surface_container_lowest surface_container_low
surface_container surface_container_high surface_container_highest surface_bright
on_surface on_surface_variant primary on_primary primary_container on_primary_container
secondary on_secondary tertiary on_tertiary error on_error outline outline_variant shadow""".split()


def checked(value):
    if isinstance(value, dict):
        value = value["dark"]["color"]
    if not isinstance(value, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        raise ValueError("Invalid palette entry")
    return value.lower()


def luminance(color):
    channels = [v / 255 for v in bytes.fromhex(color[1:])]
    return sum(w * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4)
               for w, v in zip((.2126, .7152, .0722), channels))


def palette(data):
    c = {k: checked(data["colors"][k]) for k in ROLES}
    if luminance(c["surface"]) > .15:
        raise ValueError("Expected a dark palette")
    for fg, bg in (("on_surface", "surface"), ("on_surface", "surface_container"),
                   ("on_primary", "primary"), ("primary", "surface_container")):
        low, high = sorted((luminance(c[fg]), luminance(c[bg])))
        if (high + .05) / (low + .05) < 4.5:
            raise ValueError(f"Insufficient contrast for {fg} on {bg}")
    return c


def fallback(image):
    if not image.is_absolute() or not image.is_file():
        raise ValueError("No local wallpaper thumbnail available")
    result = subprocess.run(
        ["matugen", "image", "--dry-run", "--source-color-index", "0", "-c",
         str(HERE / "fallback.toml"), "-m", "dark", "-j", "hex", str(image)],
        capture_output=True, check=True, timeout=15)
    return json.loads(result.stdout)


def identity(state):
    return state.get("path") or state.get("thumb")


def overrides(root):
    path = root / "hypr/theme/overrides.json"
    entries = json.loads(path.read_text()) if path.exists() else {}
    if not isinstance(entries, dict):
        raise ValueError("Expected a JSON object in overrides.json")
    return entries


def change(root, key, value):
    entries = overrides(root)
    if value is None:
        entries.pop(key, None)
    else:
        entries[key] = checked(value)
    publish({"hypr/theme/overrides.json": json.dumps(entries, indent=2, sort_keys=True) + "\n"}, root)


def from_color(seed):
    seed = checked(seed)
    result = subprocess.run(
        ["matugen", "color", "hex", seed, "--dry-run", "-c", str(HERE / "fallback.toml"),
         "-m", "dark", "-j", "hex"], capture_output=True, check=True, timeout=10)
    data = json.loads(result.stdout)
    # Use the exact accent whenever readable. Keep Matugen's lighter tone otherwise.
    c = palette(data)
    light = luminance(seed) + .05
    if light >= 4.5 * (luminance(c["surface_container"]) + .05):
        data["colors"]["primary"]["dark"]["color"] = seed
        if light < 4.5 * (luminance(c["on_primary"]) + .05):
            data["colors"]["on_primary"]["dark"]["color"] = "#000000"
        data["base16"]["base0d"] = seed
    return data


def source(cache, root=CONFIG):
    scheme = cache / "scheme.json"
    state = cache / "last-wallpaper.json"
    wallpaper = json.loads(state.read_text()) if state.exists() else {}
    key = identity(wallpaper)
    try:
        seed = overrides(root).get(key)
        if seed:
            return from_color(seed)
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        print(f"Using automatic colors: {error}", file=sys.stderr)
    image = wallpaper.get("thumb") or wallpaper.get("path")
    if scheme.exists():
        data = json.loads(scheme.read_text())
        if not image or data.get("image") in (image, wallpaper.get("path")):
            return data
    if image:
        return fallback(Path(image))
    raise ValueError("Waiting for skwd to publish a wallpaper")


def render(data):
    c = palette(data)
    base = {k.lower(): v for k, v in data["base16"].items()}
    ansi = [checked(base[f"base{i:02x}"]) for i in (0, 8, 11, 10, 13, 14, 12, 5)]
    ansi += [c["outline"], *ansi[1:7], c["on_surface"]]
    kitty = dict(foreground="on_surface", background="surface", cursor="primary",
                 cursor_text_color="on_primary", selection_background="primary",
                 selection_foreground="on_primary", url_color="tertiary",
                 active_tab_background="primary", active_tab_foreground="on_primary",
                 inactive_tab_background="surface_container", inactive_tab_foreground="on_surface_variant")
    terminal = "".join(f"{key} {c[role]}\n" for key, role in kitty.items())
    terminal += "".join(f"color{i} {v}\n" for i, v in enumerate(ansi))
    lua = "return {\n" + "".join(f'    {k} = "{v[1:]}",\n' for k, v in c.items()) + "}\n"
    css = "".join(f"@define-color {k} {v};\n" for k, v in c.items())
    qt = "[ColorScheme]\n"
    for group in ("active", "inactive", "disabled"):
        text = "outline" if group == "disabled" else "on_surface"
        roles = [text, "surface_container", "surface_bright", "surface_container_highest",
                 "surface_container_lowest", "outline_variant", text, "on_surface", text,
                 "surface_container_lowest", "surface", "shadow", "primary", "on_primary",
                 "primary", "tertiary", "surface_container_low", "shadow", "surface_container_high",
                 "on_surface", "outline"]
        qt += group + "_colors=" + ", ".join(c[r] for r in roles) + "\n"
    return {
        "kitty/colors.conf": terminal,
        "waybar/colors.css": css,
        "hypr/theme/gtk.css": toolkits.gtk(c, 3),
        "hypr/theme/gtk4.css": toolkits.gtk(c, 4),
        "hypr/theme/desktop.colors": toolkits.qtengine(c, ansi[2], ansi[3]),
        "hypr/theme/qt6ct.conf": qt,
        "hypr/theme/palette.json": json.dumps(c, indent=2) + "\n",
        "hypr/theme/colors.lua": lua,
    }


def publish(files, root):
    changed = set()
    for name, content in files.items():
        path = root / name
        if path.exists() and path.read_text() == content:
            continue
        path.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as tmp:
            tmp.write(content)
        try:
            os.replace(tmp.name, path)
        finally:
            Path(tmp.name).unlink(missing_ok=True)
        changed.add(name)
    return changed


def sync(cache, root):
    try:
        changed = publish(render(source(cache, root)), root)
    except (OSError, KeyError, TypeError, ValueError, AttributeError, subprocess.SubprocessError) as error:
        print(f"Theme sync skipped: {error}", file=sys.stderr)
        return False
    if changed:
        print("Updated", ", ".join(sorted(changed)), flush=True)
        if root == CONFIG and "kitty/colors.conf" in changed and (root / "kitty/kitty.conf").exists():
            subprocess.run(["pkill", "-USR1", "-u", str(os.getuid()), "-x", "kitty"], check=False)
    return True


def watch(cache, root):
    from gi.repository import Gio, GLib
    cache.mkdir(parents=True, exist_ok=True)
    monitor = Gio.File.new_for_path(str(cache)).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None)
    folder = root / "hypr/theme"
    folder.mkdir(parents=True, exist_ok=True)
    preferences = Gio.File.new_for_path(str(folder)).monitor_directory(Gio.FileMonitorFlags.WATCH_MOVES, None)
    pending = None

    def refresh():
        nonlocal pending
        pending = None
        sync(cache, root)
        return GLib.SOURCE_REMOVE

    def on_change(_monitor, file, other, _event):
        nonlocal pending
        if any(f and f.get_basename() in ("scheme.json", "last-wallpaper.json", "overrides.json") for f in (file, other)):
            if pending:
                GLib.source_remove(pending)
            pending = GLib.timeout_add(800, refresh)

    monitor.connect("changed", on_change)
    preferences.connect("changed", on_change)
    refresh()
    GLib.MainLoop().run()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--watch", action="store_true")
    parser.add_argument("--cache", type=Path, default=CACHE)
    parser.add_argument("--root", type=Path, default=CONFIG)
    args = parser.parse_args()
    if args.watch:
        watch(args.cache, args.root)
    else:
        sys.exit(0 if sync(args.cache, args.root) else 1)
