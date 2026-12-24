import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.private.sessions as Sessions
import org.kde.coreaddons as KCoreAddons
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support
import "logic.js" as Logic

PlasmoidItem {
    id: start

    property string query: ""
    readonly property var pins: Logic.parse(Plasmoid.configuration.pins)
    function setPins(list) { Plasmoid.configuration.pins = JSON.stringify(list); }

    Plasmoid.icon: Plasmoid.configuration.icon
    toolTipMainText: "Start"

    property var appsModel: null
    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        id: root
        autoPopulate: false
        appletInterface: start
        appNameFormat: 0
        flat: true
        sorted: true
        showSeparators: false
        showTopLevelItems: false
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        onRefreshed: start.appsModel = root.modelForRow(0)
        Component.onCompleted: root.refresh()
    }
    readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
        appletInterface: start
        mergeResults: true
        runners: ["krunner_services", "krunner_systemsettings", "calculator", "krunner_recentdocuments", "krunner_placesrunner"]
        query: start.query
    }

    // --- file names, from code/files.py (works without KDE's file index)
    property string filter: "all"        // all, app, file, folder, pdf, drawing, doc, image, video
    property var files: []
    readonly property bool fileSearch: Plasmoid.configuration.fileSearch
    readonly property string filesPy: "python3 -I '" + decodeURIComponent(String(Qt.resolvedUrl("../code/files.py")).replace("file://", "")).replace(/'/g, "'\\''") + "'"
    readonly property string folders: quoted(JSON.stringify({ folders: Array.from(Plasmoid.configuration.searchFolders ?? []), skip: Array.from(Plasmoid.configuration.skipFolders ?? []) }))
    property string wanted: ""
    property bool waiting: false          // for the answer to `wanted`; the first one after a change of folders takes seconds
    readonly property bool looking: ask.running || waiting
    // Safe inside single quotes in a shell command
    function quoted(text: string): string { return "'" + encodeURIComponent(text).replace(/'/g, "%27") + "'"; }
    onQueryChanged: ask.restart()
    onFilterChanged: ask.restart()
    readonly property Timer ask: Timer {
        interval: 150
        onTriggered: {
            const q = start.query.trim();
            start.wanted = (q || start.filter !== "all") && start.filter !== "app" && Plasmoid.configuration.fileSearch ? start.filesPy + " search " + start.folders + " " + start.quoted(q) + " " + start.filter : "";
            start.waiting = !!start.wanted;
            if (start.wanted) shell.connectSource(start.wanted); else start.files = [];
        }
    }
    P5Support.DataSource {
        id: shell
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source);
            if (source === start.wanted) {
                start.waiting = false;
                try { start.files = JSON.parse(data.stdout); } catch (e) { start.files = []; }
            } else if (source.startsWith(start.filesPy + " refresh") && start.wanted) ask.restart();
        }
    }
    function refreshFiles(): void { if (Plasmoid.configuration.fileSearch) shell.connectSource(filesPy + " refresh " + folders); }
    function fileUrl(path: string): string { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    function openFile(path: string): void { Qt.openUrlExternally(fileUrl(path)); close(); }
    function showInFiles(path: string): void {
        shell.connectSource("gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 --method org.freedesktop.FileManager1.ShowItems '[\"" + fileUrl(path).replace(/'/g, "%27") + "\"]' ''");
        close();
    }
    readonly property Sessions.SessionManagement session: Sessions.SessionManagement {}
    readonly property KCoreAddons.KUser user: KCoreAddons.KUser {}

    // id -> name, icon and row of every installed app
    property var apps: ({})
    Instantiator {
        id: index
        model: start.appsModel
        delegate: QtObject {
            required property int index
            required property var model
        }
        onObjectAdded: rebuild.restart()
        onObjectRemoved: rebuild.restart()
    }
    Timer {
        id: rebuild
        interval: 80
        onTriggered: {
            const found = {};
            for (let i = 0; i < index.count; i++) {
                const m = index.objectAt(i)?.model;
                if (m?.favoriteId) found[m.favoriteId] = { name: m.display, icon: m.decoration, row: i };
            }
            start.apps = found;
        }
    }
    function lookup(id) { return start.apps[id] ?? { name: String(id).replace(/\.desktop$/, ""), icon: "application-x-executable", row: -1 }; }
    function launch(id) {
        const row = lookup(id).row;
        if (row >= 0) appsModel.trigger(row, "", null);
        close();
    }
    function close() { dialog.visible = false; }
    function openSettings(): void { close(); Plasmoid.internalAction("configure")?.trigger(); }

    // The panel's own popup follows the Plasma theme's small corners, so Start draws its own window.
    PlasmaCore.Dialog {
        id: dialog
        objectName: "popupWindow"
        flags: Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint
        location: PlasmaCore.Types.Floating
        backgroundHints: PlasmaCore.Types.NoBackground
        hideOnWindowDeactivate: true
        property double closedAt: 0
        readonly property rect area: Plasmoid.containment ? Plasmoid.containment.availableScreenRect : Qt.rect(0, 0, 1280, 800)
        onVisibleChanged: {
            resizing = false;
            if (visible) { place(); view.reset(); start.refreshFiles(); requestActivate(); }
            else { closedAt = Date.now(); view.keepName(); }
        }
        onWidthChanged: sized()
        onHeightChanged: sized()

        // Dragging a corner. KWin won't resize this kind of window, and moving it under the pointer jitters, so for
        // the drag the window grows once to all the room it has (see-through) and only the view inside changes size.
        property bool resizing: false
        property double since: 0
        property size live
        property point grab
        readonly property bool holdRight: view.freeEdges & Qt.LeftEdge
        readonly property bool holdBottom: view.freeEdges & Qt.TopEdge
        function sized(): void { if (visible && !resizing) place(); }
        function startResize(p: point): void {
            const s = Plasmoid.containment.screenGeometry, l = s.x + area.x, t = s.y + area.y;
            const w = width, h = height, x0 = x, y0 = y;
            grab = Qt.point(holdRight ? p.x : w - p.x, holdBottom ? p.y : h - p.y);
            live = Qt.size(w, h);
            since = Date.now();
            frame.room = Qt.size(Math.min(area.width, holdRight ? x0 + w - l : l + area.width - x0), Math.min(area.height, holdBottom ? y0 + h - t : t + area.height - y0));
            resizing = true;       // only once the room is set: an empty window crashes plasmashell
            if (holdRight) x = l;
            if (holdBottom) y = t;
        }
        function dragTo(p: point, edges: int): void {
            if (!resizing || Date.now() - since < 120) return;      // the window is still growing: old positions
            const r = frame.room, u = Kirigami.Units.gridUnit;
            const w = (holdRight ? r.width - p.x : p.x) + grab.x, h = (holdBottom ? r.height - p.y : p.y) + grab.y;
            live = Qt.size(edges & (Qt.LeftEdge | Qt.RightEdge) ? Math.round(Math.max(u * 30, Math.min(w, r.width))) : live.width,
                           edges & (Qt.TopEdge | Qt.BottomEdge) ? Math.round(Math.max(u * 26, Math.min(h, r.height))) : live.height);
        }
        function endResize(): void {
            if (!resizing) return;
            Plasmoid.configuration.popupW = live.width;
            Plasmoid.configuration.popupH = live.height;
            resizing = false;
            place();
        }

        // The zoom, resolution or panel changed: drop a drag in progress and go back beside the button
        readonly property rect screenRect: Plasmoid.containment ? Plasmoid.containment.screenGeometry : Qt.rect(0, 0, 1280, 800)
        onAreaChanged: followScreen()
        onScreenRectChanged: followScreen()
        function followScreen(): void { resizing = false; if (visible) { place(); replace.restart(); } }
        property Timer replace: Timer { interval: 300; onTriggered: if (dialog.visible && !dialog.resizing) dialog.place() }      // the panel moves a little later

        // Beside the button, whichever edge the panel is on, kept on this screen.
        function place(): void {
            const s = Plasmoid.containment.screenGeometry, a = area, gap = 2;
            const b = button ? button.mapToGlobal(0, 0) : Qt.point(s.x, s.y);
            let px = b.x, py = b.y;
            if (Plasmoid.location === PlasmaCore.Types.RightEdge) px = s.x + a.x + a.width - width - gap;
            else if (Plasmoid.location === PlasmaCore.Types.LeftEdge) px = s.x + a.x + gap;
            else if (Plasmoid.location === PlasmaCore.Types.TopEdge) py = s.y + a.y + gap;
            else py = s.y + a.y + a.height - height - gap;
            x = Math.max(s.x + a.x, Math.min(px, s.x + a.x + a.width - width));
            y = Math.max(s.y + a.y, Math.min(py, s.y + a.y + a.height - height));
        }
        mainItem: Item {
            id: frame
            property size room
            readonly property real normalW: Math.min(Plasmoid.configuration.popupW || Kirigami.Units.gridUnit * 60, dialog.area.width - 20)
            readonly property real normalH: Math.min(Plasmoid.configuration.popupH || Kirigami.Units.gridUnit * 56, dialog.area.height - 20)
            width: dialog.resizing && room.width > 0 ? room.width : normalW
            height: dialog.resizing && room.height > 0 ? room.height : normalH
            StartView {
                id: view
                launcher: start
                focus: true
                width: dialog.resizing ? dialog.live.width : frame.normalW
                height: dialog.resizing ? dialog.live.height : frame.normalH
                x: dialog.holdRight ? frame.width - width : 0
                y: dialog.holdBottom ? frame.height - height : 0
                // The two sides not held by the panel or the button
                freeEdges: (Plasmoid.location === PlasmaCore.Types.RightEdge ? Qt.LeftEdge : Qt.RightEdge)
                         | (Plasmoid.location === PlasmaCore.Types.BottomEdge ? Qt.TopEdge : Qt.BottomEdge)
                onResizeStarted: (item, x, y) => dialog.startResize(item.mapToItem(frame, x, y))
                onResizeMoved: (item, x, y, edges) => dialog.dragTo(item.mapToItem(frame, x, y), edges)
                onResizeEnded: dialog.endResize()
            }
        }
    }
    property Item button: null
    function toggle(): void {
        // Clicking the button while Start is open first closes it by taking the focus; don't open it straight again.
        if (dialog.visible) dialog.visible = false;
        else if (Date.now() - dialog.closedAt > 250) dialog.visible = true;
    }
    activationTogglesExpanded: false
    Plasmoid.onActivated: toggle()

    preferredRepresentation: fullRepresentation
    fullRepresentation: MouseArea {
        id: area
        Layout.minimumWidth: Plasmoid.formFactor === PlasmaCore.Types.Horizontal ? height : 0
        Layout.minimumHeight: Plasmoid.formFactor === PlasmaCore.Types.Vertical ? width : 0
        hoverEnabled: true
        Component.onCompleted: start.button = area
        onClicked: start.toggle()
        Kirigami.Icon {
            anchors.fill: parent
            active: area.containsMouse
            source: Plasmoid.icon
        }
    }
}
