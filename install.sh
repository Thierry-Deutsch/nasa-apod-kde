#!/bin/sh
# Installs (or updates) the NASA APOD wallpaper for the current user (KDE Plasma 5).
#   ./install.sh            install or update
#   ./install.sh --remove   uninstall
set -e

ID="io.github.thierrydeutsch.nasaapod"
DOMAIN="plasma_wallpaper_$ID"
HERE=$(cd "$(dirname "$0")" && pwd)
LOCALE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/locale"

if ! command -v kpackagetool5 >/dev/null 2>&1; then
    echo "kpackagetool5 not found: is KDE Plasma 5 installed?" >&2
    exit 1
fi

if [ "$1" = "--remove" ] || [ "$1" = "-r" ]; then
    kpackagetool5 --type Plasma/Wallpaper --remove "$ID"
    rm -f "$LOCALE_DIR"/*/LC_MESSAGES/"$DOMAIN".mo
    echo "Removed. Downloaded pictures are kept in ~/.cache/nasa-apod."
    exit 0
fi

if kpackagetool5 --type Plasma/Wallpaper --show "$ID" >/dev/null 2>&1; then
    kpackagetool5 --type Plasma/Wallpaper --upgrade "$HERE/package"
else
    kpackagetool5 --type Plasma/Wallpaper --install "$HERE/package"
fi

# Translations (optional: needs msgfmt from gettext).
if command -v msgfmt >/dev/null 2>&1; then
    for po in "$HERE"/po/*.po; do
        [ -e "$po" ] || continue
        lang=$(basename "$po" .po)
        mkdir -p "$LOCALE_DIR/$lang/LC_MESSAGES"
        msgfmt -o "$LOCALE_DIR/$lang/LC_MESSAGES/$DOMAIN.mo" "$po"
    done
else
    echo "msgfmt not found (package gettext): the wallpaper will be in English."
fi

for dep in curl wget; do
    if command -v "$dep" >/dev/null 2>&1; then found=1; fi
done
[ -n "$found" ] || echo "Warning: neither curl nor wget is installed, pictures will not be cached." >&2

echo
echo "Installed. Restart Plasma to load the new version:"
echo "    kquitapp5 plasmashell; kstart5 plasmashell"
echo "then: right click on the desktop > Configure Desktop and Wallpaper > Wallpaper type > NASA APOD."
