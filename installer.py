"""Install Hyprglass for the current user. Only pacman needs sudo."""
import argparse
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent
HOME = Path.home()
CONFIG = HOME / ".config"
BACKUPS = Path(os.getenv("XDG_STATE_HOME") or HOME / ".local/state") / "hyprglass"
ENTRY = "hypr/hyprland.lua"


def package_plan(toolkits):
    def missing(kind):
        names = (ROOT / "packages" / (kind + ".txt")).read_text().split()
        if toolkits:
            names += (ROOT / "packages" / ("toolkits-" + kind + ".txt")).read_text().split()
        if not shutil.which("pacman"):
            return names
        result = subprocess.run(["pacman", "-T", *names], text=True, stdout=subprocess.PIPE)
        if result.returncode not in (0, 127):
            raise ValueError("pacman could not check dependencies")
        return result.stdout.split()
    return missing("arch"), missing("aur")


def packages(arch, aur):
    helper = shutil.which("paru") or shutil.which("yay")
    if aur and not helper:
        raise ValueError("Install paru or yay first, or install the listed AUR packages manually.")
    if arch:
        subprocess.run(["sudo", "pacman", "-S", "--needed", *arch], check=True)
    if aur:
        subprocess.run([helper, "-S", "--needed", *aur], check=True)


def devices(bar, sysfs=Path("/sys/class")):
    def read(path):
        try:
            return path.read_text().strip()
        except OSError:
            return ""
    net = sorted((sysfs / "net").glob("*"), key=lambda d: (read(d / "operstate") != "up", d.name))
    wifi = [d for d in net if (d / "wireless").exists() or (d / "phy80211").exists()]
    wired = [d for d in net if d not in wifi and (d / "device").exists() and read(d / "type") == "1"]
    batteries = [d for d in sorted((sysfs / "power_supply").glob("*"))
                 if read(d / "type") == "Battery" and read(d / "scope") != "Device"]
    for key, field, found in [("network", "interface", wired), ("network#wifi", "interface", wifi),
                              ("battery", "bat", batteries)]:
        if found:
            bar[key][field] = found[0].name
        elif key == "battery":
            bar["modules-right"].remove(key)
        print(f"  {key}: {bar[key].get(field, 'hidden')}")


def target(name):
    # Never follow a dotfiles symlink or a path outside the config root.
    parts = Path(name).parts
    if not parts or Path(name).is_absolute() or ".." in parts:
        raise ValueError(f"Unsafe relative path: {name}")
    path = CONFIG
    for part in ("", *parts):
        path /= part
        if path.is_symlink():
            raise ValueError(f"Symlink detected at {path}. Manage this path manually.")
    if path.exists() and not path.is_file():
        raise ValueError(f"Expected a regular file at {path}")
    return path


def plan(args):
    files = {}
    base = ROOT / "config"
    for src in sorted(base.rglob("*")):
        if src.is_symlink():
            raise ValueError(f"Unexpected source link: {src}")
        if not src.is_file() or "__pycache__" in src.relative_to(base).parts:
            continue
        name = src.relative_to(base).as_posix()
        path = target(name)
        if name == "hypr/theme/overrides.json":
            continue
        if name == "skwd-wall-v2/config.json" and path.exists():
            print("Keeping existing skwd settings")
            continue
        data = src.read_bytes()
        if name == ENTRY:
            text = data.decode().replace('scale = "1"', f'scale = "{args.scale:g}"')
            if args.toolkits:
                text = text.replace('-- Optional QtEngine integration',
                                    'hl.env("QT_QPA_PLATFORMTHEME", "qtengine")')
            data = text.encode()
        if name == "waybar/config.jsonc":
            bar = json.loads(data)
            devices(bar)
            data = (json.dumps(bar, ensure_ascii=False, indent=2) + "\n").encode()
        executable = name in {"hypr/scripts/screenshot", "hypr/scripts/session-check",
                              "hypr/theme/start.sh", "waybar/start"}
        files[name] = (data, 0o755 if executable else 0o644)
    if args.toolkits:
        qt = json.loads((ROOT / "toolkits/qtengine/config.json").read_text())
        qt["theme"]["colorScheme"] = str(CONFIG / qt["theme"]["colorScheme"])
        files["qtengine/config.json"] = ((json.dumps(qt, indent=2) + "\n").encode(), 0o644)
        for version, css in [(3, "gtk.css"), (4, "gtk4.css")]:
            name = f"gtk-{version}.0/gtk.css"
            path = target(name)
            old = path.read_bytes() if path.exists() else b""
            line = f'@import url("../hypr/theme/{css}");\n'.encode()
            files[name] = (old if line.strip() in old else line + old, 0o644)
        settings = "gtk-3.0/settings.ini"
        if not target(settings).exists():
            files[settings] = (b"[Settings]\ngtk-theme-name=adw-gtk3-dark\ngtk-icon-theme-name=Papirus-Dark\n", 0o644)
    # Activate the entry point only after all imported modules are in place.
    files[ENTRY] = files.pop(ENTRY)
    return files


def current(path):
    if not path.exists():
        return None
    return path.read_bytes(), stat.S_IMODE(path.stat().st_mode)


def write(path, value):
    if value is None:
        path.unlink(missing_ok=True)
        return
    data, mode = value
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as tmp:
        temp = Path(tmp.name)
        try:
            tmp.write(data)
            tmp.close()
            temp.chmod(mode)
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)


def digest(value):
    return None if value is None else hashlib.sha256(value[0]).hexdigest()


def restore_plan(label):
    if not label or Path(label).name != label or label in (".", ".."):
        raise ValueError("Provide the backup ID shown at installation")
    saved = BACKUPS / label
    records = json.loads((saved / "manifest.json").read_text())
    files = {}
    for name, record in records.items():
        target(name)
        value = current(saved / "original" / name)
        if digest(value) != record["before"]:
            raise ValueError(f"Missing or damaged backup for {name}")
        files[name] = value
    return files


def apply(changes):
    BACKUPS.mkdir(parents=True, exist_ok=True)
    saved = Path(tempfile.mkdtemp(prefix=datetime.now().strftime("%Y%m%d-%H%M%S-"), dir=BACKUPS))
    records = {}
    for name, (old, new) in changes.items():
        if old is not None:
            write(saved / "original" / name, old)
        records[name] = {"before": digest(old), "after": digest(new)}
    (saved / "manifest.json").write_text(json.dumps(records, indent=2) + "\n")
    print("Backup:", saved, flush=True)
    done = []
    try:
        for name, (old, new) in changes.items():
            path = target(name)
            if current(path) != old:
                raise ValueError(f"{name} changed during install. Retry when idle.")
            write(path, new)
            done.append(name)
    except (Exception, KeyboardInterrupt):
        for name in reversed(done):
            write(target(name), changes[name][0])
        raise
    print(f"Undo this operation with bash install.sh --restore {saved.name}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="preview without changes")
    parser.add_argument("--no-packages", action="store_true", help="skip pacman and AUR installation")
    parser.add_argument("--toolkits", action="store_true", help="also integrate GTK and QtEngine")
    parser.add_argument("--scale", type=float, default=1, help="monitor scale, default 1")
    parser.add_argument("--restore", metavar="ID", help="restore files from a previous backup")
    parser.add_argument("--yes", "-y", action="store_true", help="skip the file confirmation")
    args = parser.parse_args()
    if os.geteuid() == 0 and not args.dry_run:
        raise ValueError("Run as your normal desktop user, without sudo.")
    if not 0.5 <= args.scale <= 4:
        raise ValueError("Choose a scale between 0.5 and 4")
    if os.getenv("XDG_CONFIG_HOME") and Path(os.environ["XDG_CONFIG_HOME"]) != CONFIG:
        raise ValueError("This desktop requires the standard ~/.config directory.")
    if not BACKUPS.is_absolute():
        raise ValueError("XDG_STATE_HOME must be an absolute path.")
    if args.restore:
        files = restore_plan(args.restore)
    else:
        files = plan(args)
    install_pkgs = not args.restore and not args.no_packages
    if install_pkgs:
        arch, aur = package_plan(args.toolkits)
        print("Missing Arch packages:", " ".join(arch) or "none")
        print("Missing AUR packages:", " ".join(aur) or "none")
    changes = {}
    for name, value in files.items():
        old = current(target(name))
        if not args.restore and old is not None and value is not None:
            value = (value[0], value[1] & (old[1] | 0o700))
        if old != value:
            action = "remove" if value is None else "create" if old is None else "replace"
            print(f"  {action:7} {name}")
            changes[name] = (old, value)
    print(f"{len(changes)} file changes under {CONFIG}")
    if args.dry_run:
        print("Dry run. Nothing changed.")
        return
    if not changes and not (install_pkgs and (arch or aur)):
        return
    if not args.yes and input("Continue with these changes? [y/N] ").strip().lower() not in ("y","yes"):
        print("Cancelled.")
        return
    if install_pkgs:
        if not shutil.which("pacman"):
            raise ValueError("This installer targets Arch Linux. See README.md.")
        packages(arch, aur)
    if changes:
        apply(changes)
    if not args.restore:
        print("Use Super + X to select a wallpaper. Run ~/.config/hypr/scripts/session-check after login.")
    print("Start a fresh Hyprland session to use the changes.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, KeyboardInterrupt, EOFError) as error:
        sys.exit(f"Stopped: {error}")
