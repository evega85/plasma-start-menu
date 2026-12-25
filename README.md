# Start Folders

A start menu for KDE Plasma 6 with app folders: drop one app on another and they become a folder, like on a phone or in Windows 11.

![Pinned apps and folders](screenshots/pinned.png)

| Open folder | Search |
|---|---|
| ![Folder](screenshots/folder.png) | ![Search](screenshots/search.png) |

## What it does
- **Folders:** drag one pinned app onto another. Click a folder's name to rename it. Drag an app out to remove it.
- **All apps:** listed by letter, in rows of icons. Click a letter to jump.
- **Search:** apps, system settings, sums, recent documents, and file names in the folders you choose.
- **Filter:** only PDFs, drawings, documents, pictures and so on. Or type an extension, such as `cabin .dwg`. A filter with no words shows the newest files.
- **Resize:** drag the marked corner or a free edge. The size is remembered.
- **Settings:** click your picture at the bottom left for the menu's own settings, or the gear for System Settings.
- Works with the panel on any side of the screen.

## Install
```
git clone https://github.com/evega85/plasma-start-menu.git
kpackagetool6 -t Plasma/Applet -i plasma-start-menu/package
```
Then right-click the panel, choose Add Widgets, and add **Start Folders**.

To open it with the Windows (Meta) key: open the menu, click your picture, then Keyboard Shortcuts. If another launcher uses the key, take it off there first.

To update, use `-u` instead of `-i`, then restart Plasma: `systemctl --user restart plasma-plasmashell`.

## Scrolling
Scroll down past the end of your pins to open All apps, and up past its top to go back.

## File search
- Paste a full path (`/…`, `~/…` or `file://…`) to get that file or folder. If it has moved, files of the same name are listed, best folder match first.
- It searches names only, never what is inside files. Nothing leaves your computer.
- It scans your chosen folders when the menu opens, at most once a minute, and keeps the list in `~/.cache/start-folders`.
- A drive that is not connected keeps its place in the list, so its files are found again as soon as it is back.
- Hidden folders and a few program folders, such as `node_modules`, are skipped. Add your own in the settings.
- Slow network or cloud drive? Keep a folder holding only its file names, and add it as `~/CloudNames = ~/Cloud`. Results open from the real place and show a small cloud.
- Needs Python 3. `zstd` and `ripgrep` make it faster but are optional.
- It can be turned off in the settings.

## Known limits
- Made and tested on Plasma 6.6 with Wayland. Not tested on X11 or older versions.
- English only for now.
- Shared as is. Bug reports are welcome, but answers may be slow.

## Tests
```
node test/logic.test.mjs
python3 test/grid_test.py /tmp      # needs PySide6
```

## License
GPL-3.0-or-later. See [LICENSE](LICENSE).
