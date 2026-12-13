#!/bin/sh
set -eu
unit=hypr-wallpaper-theme.service
if systemctl --user is-active --quiet "$unit"; then
    exit 0
fi
exec systemd-run --user --collect --unit="$unit" --property=Restart=on-failure \
    --property=RestartSec=5 --property=PartOf=graphical-session.target \
    /usr/bin/python3 "$HOME/.config/hypr/theme/sync.py" --watch
