#!/bin/bash
# Try the widget in a hidden Plasma session, with a simulated mouse. Your own desktop is not touched.
#   run.sh <empty work folder> [bottom|left|top|right] [1 = also open a folder, search and open the settings; wheel or wheel-long = scroll, results in t-<side>/wheel.txt]
# Pictures land in <work folder>/t-<side>/{a,b,c,d}.png and the log in app.log. Needs kwin_wayland, spectacle, gcc, wayland-scanner.
set -e
here="$(dirname "$(readlink -f "$0")")"; mkdir -p "$1"; W="$(readlink -f "$1")"; side="${2:-bottom}"
case $side in bottom) l=4 f=2;; left) l=5 f=3;; top) l=3 f=2;; right) l=6 f=3;; esac
if [ ! -x "$W/drag" ]; then
  wayland-scanner client-header "$here/fi.xml" "$W/fi.h"; wayland-scanner private-code "$here/fi.xml" "$W/fi.c"
  gcc -I"$W" -o "$W/drag" "$here/drag.c" "$W/fi.c" -lwayland-client -lm
fi
mkdir -p "$W/fs/demo/Projects/Cabin" "$W/fs/demo/Photos" "$W/fs/demo/Skipme" "$W/fs/names/Work"
touch "$W/fs/demo/Projects/Cabin/Cabin "{"floor plan.pdf","site plan.dwg",budget.xlsx} "$W/fs/demo/Photos/cabin-lake.jpg" "$W/fs/demo/Skipme/cabin hidden.txt" "$W/fs/names/Work/cabin cloud.pdf"
python3 "$here/mk.py" "$W" "$here/../../package" "$side" $l $f "${3:-0}"
printf '[General]\nLastSeenVersion=%s\n' "$(plasmashell --version | grep -oE '[0-9.]+$')" > "$W/t-$side/config/plasma-welcomerc"      # no Welcome Center for the "new" user
export T="$W/t-$side" SOCK="start-folders-$side" MORE="$3"
unset DISPLAY; export WAYLAND_DISPLAY="$SOCK"      # everything started in the test opens on its hidden screen, not on yours
# Its own runtime folder: the test session's document portal otherwise unmounts yours, and Flatpak apps can't open files
export XDG_RUNTIME_DIR="$(mktemp -d /tmp/sfrun.XXXXXX)"; trap 'fusermount3 -uq "$XDG_RUNTIME_DIR/doc" 2>/dev/null; sleep 1; rm -rf --one-file-system "$XDG_RUNTIME_DIR"' EXIT
export KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 QT_QPA_PLATFORMTHEME=kde
export XDG_MENU_PREFIX=plasma- XDG_CURRENT_DESKTOP=KDE KDE_SESSION_VERSION=6 KDE_FULL_SESSION=true
export XDG_CONFIG_DIRS="$T/config/kdedefaults:/etc/xdg" XDG_CONFIG_HOME="$T/config" XDG_CACHE_HOME="$T/cache" XDG_STATE_HOME="$T/state"
export XDG_DATA_HOME="$T/data" XDG_DATA_DIRS=/usr/local/share:/usr/share
timeout 45 dbus-run-session -- kwin_wayland --virtual --width 1600 --height 1100 --socket "$SOCK" --no-lockscreen \
  --exit-with-session "bash $T/run.sh" > "$T/kwin.log" 2>&1 </dev/null || true
grep -E '^qml: t' "$T/app.log" | tail -3 || true
grep -q '^qml: t.*ST true' "$T/app.log" || { echo "FAILED: the menu never opened, see $T"; exit 1; }
grep -E 'startfolders.*(rror|unavailable|not )' "$T/app.log" || echo "no errors from the widget"
