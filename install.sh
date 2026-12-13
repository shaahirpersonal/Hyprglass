#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
if [[ ! -x /usr/bin/python3 ]]; then
    echo 'Install Python first with sudo pacman -S --needed python' >&2
    exit 1
fi
exec /usr/bin/python3 -B installer.py "$@"
