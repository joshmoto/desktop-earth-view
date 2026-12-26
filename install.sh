#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash build.sh
if pgrep -x -u "$(id -u)" EarthView >/dev/null; then
    echo "Quit Desktop Earth View from its menu and run bash install.sh again."
    exit 1
fi
dir="$HOME/Applications"
dest="$dir/Desktop Earth View.app"
mkdir -p "$dir"
if [[ -e "$dest" ]]; then
    [[ ! -L "$dest" && "$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")" == com.joshmoto.earthview ]] || exit 1
    backup=$(mktemp -d "$dir/EarthView-backup.XXXXXX")
    mv "$dest" "$backup/"
    echo "Previous app saved in $backup"
fi
ditto "dist/Desktop Earth View.app" "$dest"
open "$dest"
