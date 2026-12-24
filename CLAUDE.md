# Start Folders: notes for working on it
Public-bound project: no names, clients, private paths or logos in code, docs, pictures or commits.
- Syntax: `/usr/lib/qt6/bin/qmllint package/contents/ui/*.qml`. Tests: see README; `test/desktop/run.sh <folder> <side> 1` runs it in a hidden Plasma session. Never test in the live desktop.
- After changing it: `kpackagetool6 -t Plasma/Applet -u package`, then a plasmashell restart loads it (ask first).
- The menu draws its own `PlasmaCore.Dialog`. Never let that window have zero size: plasmashell crashes.
- KWin ignores `startSystemResize` for it, and Qt menus and tooltips can land in the wrong place in it, so resizing and lists (`sheet`) are done in the view.
- QML lists are not JS arrays: use `Logic.isFolder`, not `Array.isArray`.
- Text that goes to the shell must pass through `quoted()`.
- `run.sh` points everything at its hidden screen (`WAYLAND_DISPLAY`); without that KDE opened its Welcome Center on the real one at every run.
- `run.sh` also has its own `XDG_RUNTIME_DIR`. Without it the test's document portal unmounted the real one, and Flatpak apps could not open files until `systemctl --user restart xdg-document-portal`.
