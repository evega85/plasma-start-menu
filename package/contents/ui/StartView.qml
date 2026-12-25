import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC
import org.kde.plasma.extras as PlasmaExtras
import "logic.js" as Logic

FocusScope {
    id: view
    required property var launcher
    property bool allApps: false
    property bool letters: false
    readonly property var groups: allApps ? Logic.byLetter(launcher.apps) : []
    onAllAppsChanged: letters = false
    property int folder: -1
    readonly property var openEntry: folder >= 0 && Logic.isFolder(launcher.pins[folder]) ? launcher.pins[folder] : null
    readonly property bool searching: search.text.length > 0 || launcher.filter !== "all"
    onOpenEntryChanged: if (!openEntry) folder = -1

    property int freeEdges: 0
    signal resizeStarted(Item item, real x, real y)
    signal resizeMoved(Item item, real x, real y, int edges)
    signal resizeEnded()
    readonly property int unit: Kirigami.Units.gridUnit
    readonly property int inset: 20       // gap between the window edge and the search box, same on top and sides
    readonly property real corner: search.height / 2 + inset      // same centre as the search box's round ends
    readonly property int margin: 12      // see-through edge that holds the shadow
    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    function reset() { sheet.close(); search.text = ""; launcher.filter = "all"; launcher.files = []; allApps = false; folder = -1; search.forceActiveFocus(); }
    function openAt(i) { folder = i; }
    // A folder name being typed is kept however it is left: Enter, a click elsewhere, Esc, or closing the menu
    property var draftName: null
    function keepName() {
        const d = draftName;
        draftName = null;
        if (d) launcher.setPins(Logic.rename(launcher.pins, d.folder, d.text));
    }
    onFolderChanged: { keepName(); if (folder < 0) search.forceActiveFocus(); }
    Kirigami.ShadowedRectangle {
        anchors.fill: parent
        anchors.margins: view.margin
        radius: view.corner
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        shadow.size: view.margin
        shadow.color: "#80000000"
        shadow.yOffset: 2
        // Bottom band with the user and the power buttons
        Kirigami.ShadowedRectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
            height: footer.height + 20
            corners { topLeftRadius: 0; topRightRadius: 0; bottomLeftRadius: view.corner - 1; bottomRightRadius: view.corner - 1 }
            color: Qt.alpha(Kirigami.Theme.textColor, 0.05)
        }
    }

    Component { id: appIcon; Kirigami.Icon { anchors.fill: parent } }

    Keys.onEscapePressed: {
        if (sheet.visible) sheet.close();
        else if (folder >= 0) folder = -1;
        else if (search.text) search.text = "";
        else if (searching) launcher.filter = "all";
        else if (letters) letters = false;
        else if (allApps) allApps = false;
        else launcher.close();
    }

    // Right-click lists. (Qt's own menus land in the wrong place in this kind of window, so Sheet draws them.)
    QtObject {
        id: menu
        function pinning(app) {
            const pinned = Logic.isPinned(view.launcher.pins, app);
            return { text: pinned ? "Unpin" : "Pin to Start", icon: pinned ? "window-unpin" : "window-pin",
                     run: () => view.launcher.setPins(pinned ? Logic.unpin(view.launcher.pins, app) : Logic.pin(view.launcher.pins, app)) };
        }
        function forPin(i, item, x, y) {
            const pin = view.launcher.pins[i];
            if (!Logic.isFolder(pin)) return forApp(pin.id, item, x, y);
            sheet.show([{ text: "Open", icon: "folder-open", run: () => view.openAt(i) },
                        { text: "Ungroup", icon: "object-ungroup", run: () => view.launcher.setPins(Logic.ungroup(view.launcher.pins, i)) }], item, x, y);
        }
        function forApp(id, item, x, y) {
            view.keepName();
            if (id) sheet.show([{ text: "Open", icon: "document-open", run: () => view.launcher.launch(id) }, pinning(id)], item, x, y);
        }
        function forFile(path, item, x, y) {
            sheet.show([{ text: "Open", icon: "document-open", run: () => view.launcher.openFile(path) },
                        { text: "Show in Files", icon: "folder-open", run: () => view.launcher.showInFiles(path) }], item, x, y);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors { leftMargin: view.margin + view.inset; rightMargin: view.margin + view.inset; topMargin: view.margin + view.inset; bottomMargin: view.margin + 10 }
        spacing: 16

        PlasmaExtras.SearchField {
            id: search
            Layout.fillWidth: true
            focus: true
            implicitHeight: 44
            // Search icon on the centre of the box's round end, its left edge in line with the avatar's
            Component.onCompleted: {
                for (const c of children) if (String(c.source) === "search") c.anchors.leftMargin = Qt.binding(() => (search.height - c.width) / 2);
            }
            leftPadding: 38
            // Our own clear and filter buttons, as far in from the round end as the search icon is on the left
            rightActions: []
            rightPadding: tools.width + 14
            placeholderText: view.launcher.filter === "all" ? (view.launcher.fileSearch ? "Search apps and files…" : "Search…") : "Search " + tools.names[view.launcher.filter].replace(/^[A-Z](?=[a-z])/, c => c.toLowerCase()) + "…"
            Row {
                id: tools
                readonly property var names: ({ all: "Everything", app: "Apps and settings", file: "All files", folder: "Folders", pdf: "PDFs", drawing: "Drawings (DWG, RVT, IFC…)", doc: "Documents", image: "Pictures", video: "Video and audio" })
                readonly property var brief: ({ app: "Apps", file: "Files", folder: "Folders", pdf: "PDF", drawing: "Drawings", doc: "Documents", image: "Pictures", video: "Media" })
                readonly property bool filtered: view.launcher.filter !== "all"
                anchors { right: parent.right; rightMargin: (search.height - 32) / 2; verticalCenter: parent.verticalCenter }
                component Tool: MouseArea {
                    property string icon
                    property string tip
                    width: 32; height: 32
                    hoverEnabled: true
                    cursorShape: Qt.ArrowCursor
                    Rectangle { anchors.fill: parent; radius: 16; color: parent.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.12) : "transparent" }
                    Kirigami.Icon { anchors.centerIn: parent; width: 16; height: 16; source: parent.icon; visible: !!parent.icon }
                    Accessible.role: Accessible.Button
                    Accessible.name: tip
                }
                Tool {
                    icon: "window-close-symbolic"; tip: "Clear"
                    visible: search.text.length > 0
                    onClicked: { search.text = ""; search.forceActiveFocus(); }
                }
                Tool {
                    id: filterButton
                    icon: tools.filtered ? "" : "view-filter-symbolic"
                    tip: "Choose what to search for"
                    width: tools.filtered ? chip.implicitWidth + 24 : 32
                    onClicked: sheet.show((view.launcher.fileSearch ? ["all", "app", "file", "folder", "pdf", "drawing", "doc", "image", "video"] : ["all", "app"]).map(f => ({
                        text: tools.names[f], checked: view.launcher.filter === f, run: () => { view.launcher.filter = f; view.folder = -1; } })), filterButton, width, height + 10, true)
                    Rectangle {
                        anchors.fill: parent; anchors.topMargin: 3; anchors.bottomMargin: 3
                        radius: height / 2
                        visible: tools.filtered
                        color: Qt.alpha(Kirigami.Theme.highlightColor, 0.35)
                        PC.Label { id: chip; anchors.centerIn: parent; text: tools.brief[view.launcher.filter] ?? "" }
                    }
                }
            }
            background: Rectangle {
                radius: height / 2
                color: Qt.alpha(Kirigami.Theme.textColor, 0.07)
                border.width: 1
                border.color: search.activeFocus ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.15)
            }
            onTextChanged: { view.launcher.query = text; if (text) view.folder = -1; }
            Keys.onDownPressed: results.incrementCurrentIndex()
            Keys.onUpPressed: results.decrementCurrentIndex()
            onAccepted: if (view.searching) results.run(Math.max(0, results.currentIndex))
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !view.searching
            Kirigami.Heading { level: 4; text: view.allApps ? "All apps" : "Pinned"; Layout.fillWidth: true }
            PC.ToolButton {
                text: view.allApps ? "Back" : "All apps"
                icon.name: view.allApps ? "go-previous" : "view-list-details"
                onClicked: { view.folder = -1; view.allApps = !view.allApps; search.forceActiveFocus(); }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Flickable {
                id: pinnedPage
                anchors.fill: parent
                visible: !view.searching && !view.allApps
                contentHeight: pinGrid.height
                acceptedButtons: Qt.NoButton      // the mouse drags apps, the wheel scrolls
                PC.ScrollBar.vertical: PC.ScrollBar {}
                PC.Label {
                    visible: !view.launcher.pins.length
                    width: pinnedPage.width
                    topPadding: view.unit * 4
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    text: "Nothing pinned yet.\nOpen All apps, right-click an app and choose Pin to Start.\nThen drop one app on another to make a folder."
                }
                PinGrid {
                    id: pinGrid
                    width: pinnedPage.width - view.unit      // room for the scroll bar
                    height: Math.max(implicitHeight, pinnedPage.height)
                    opacity: view.openEntry ? 0.25 : 1
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                    enabled: !view.openEntry
                    columns: Math.max(3, Math.round(width / 125))
                    cellHeight: 128
                    iconSize: 50
                    entries: view.launcher.pins
                    lookup: view.launcher.apps && (id => view.launcher.lookup(id))
                    iconComponent: appIcon
                    textColor: Kirigami.Theme.textColor
                    accentColor: Kirigami.Theme.highlightColor
                    hoverColor: Qt.alpha(Kirigami.Theme.textColor, 0.12)
                    plateColor: Qt.alpha(Kirigami.Theme.textColor, 0.10)
                    onLaunch: id => view.launcher.launch(id)
                    onOpenFolder: i => view.openAt(i)
                    onMenuRequested: (i, x, y) => menu.forPin(i, this, x, y)
                    onGrouped: (from, onto) => view.launcher.setPins(Logic.group(entries, from, onto))
                    onMoved: (from, at) => view.launcher.setPins(Logic.move(entries, from, at))
                }
            }

            // All apps like Kickoff's: a letter, then its apps in rows; clicking a letter shows all letters to jump to
            PC.ScrollView {
                anchors.fill: parent
                visible: view.allApps && !view.searching && !view.letters
                ListView {
                    id: allList
                    model: view.groups
                    cacheBuffer: 600
                    delegate: Column {
                        id: group
                        required property var modelData
                        width: ListView.view.width - view.unit      // room for the scroll bar
                        readonly property int columns: Math.max(3, Math.round(width / 125))
                        PC.ItemDelegate {
                            width: parent.width
                            height: 36
                            contentItem: RowLayout {
                                spacing: 12
                                PC.Label { text: group.modelData.letter; font.bold: true; font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15 }
                                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(Kirigami.Theme.textColor, 0.15) }
                            }
                            onClicked: { view.letters = true; search.forceActiveFocus(); }
                        }
                        Grid {
                            columns: group.columns
                            Repeater {
                                model: group.modelData.apps
                                delegate: Item {
                                    id: app
                                    required property var modelData
                                    width: group.width / group.columns
                                    height: 122
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 3
                                        radius: 11
                                        color: appMouse.containsMouse ? Qt.alpha(Kirigami.Theme.textColor, 0.1) : "transparent"
                                    }
                                    Kirigami.Icon {
                                        id: appPicture
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 12
                                        width: 50; height: 50
                                        source: app.modelData.icon
                                        Kirigami.Icon { anchors.fill: parent; visible: !parent.valid; source: "application-x-executable" }
                                    }
                                    PC.Label {
                                        anchors { left: parent.left; right: parent.right; top: appPicture.bottom; topMargin: 6; leftMargin: 5; rightMargin: 5 }
                                        text: app.modelData.name
                                        textFormat: Text.PlainText
                                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }
                                    MouseArea {
                                        id: appMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        onClicked: mouse => { if (mouse.button === Qt.RightButton) menu.forApp(app.modelData.id, appMouse, mouse.x, mouse.y); else view.launcher.launch(app.modelData.id); }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Grid {
                anchors.centerIn: parent
                visible: view.allApps && !view.searching && view.letters
                columns: 6
                spacing: 8
                Repeater {
                    model: view.groups
                    delegate: PC.ToolButton {
                        required property int index
                        required property var modelData
                        width: 64; height: 64
                        text: modelData.letter
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.5
                        onClicked: { view.letters = false; search.forceActiveFocus(); allList.positionViewAtIndex(index, ListView.Beginning); }
                    }
                }
            }

            // What the runners found (apps, settings, sums, places), then files
            Instantiator {
                id: found
                model: search.text && view.launcher.runnerModel.count > 0 ? view.launcher.runnerModel.modelForRow(0) : null
                delegate: QtObject { required property int index; required property var model }
                onObjectAdded: merge.restart()
                onObjectRemoved: merge.restart()
                onModelChanged: merge.restart()
            }
            Connections { target: view.launcher; function onFilesChanged() { merge.restart(); } function onFilterChanged() { merge.restart(); } }
            Timer { id: merge; interval: 30; onTriggered: results.rebuild() }
            PC.ScrollView {
                anchors.fill: parent
                visible: view.searching
                ListView {
                    id: results
                    property var rows: []
                    property string forText: ""
                    model: rows
                    highlightMoveDuration: 0
                    function rebuild(): void {
                        const words = search.text.toLowerCase().split(/\s+/).filter(w => w);
                        const f = view.launcher.filter, files = view.launcher.files, seen = {}, top = [];
                        for (const file of files) seen[file.name] = true;
                        if (f === "all" || f === "app") for (let i = 0; i < found.count; i++) {
                            const m = found.objectAt(i)?.model;
                            if (!m) continue;
                            const group = String(m.group ?? "");
                            if (f === "app" && !/application|setting/i.test(group)) continue;
                            // KDE also matches loosely ("hender" gives Blender): no loose apps ahead of real file matches
                            if (files.length && /application/i.test(group) && !words.some(w => String(m.display).toLowerCase().includes(w))) continue;
                            if (seen[m.display] && !/application|setting/i.test(group)) continue;      // a recent document that is also in the files
                            top.push({ row: i, name: m.display, note: group, icon: m.decoration, app: String(m.favoriteId ?? "").replace(/^applications:/, "") });
                        }
                        const shown = files.length && f === "all" ? top.slice(0, 6) : top;
                        const list = shown.concat(files.map(x => ({ row: -1, name: x.name, note: x.dir, path: x.path, cloud: x.cloud, icon: iconFor(x) })));
                        if (shown.length) shown[0].title = "Apps and more";
                        if (list.length > shown.length) list[shown.length].title = search.text ? "Files" : "Latest";
                        // New words start at the top; late results for the same words leave the choice alone
                        const key = f + " " + search.text, keep = key === forText ? Math.max(0, currentIndex) : 0;
                        forText = key;
                        rows = list;
                        currentIndex = Math.min(keep, list.length - 1);
                    }
                    function iconFor(x): string {
                        if (x.folder) return "folder";
                        const e = x.name.toLowerCase().split(".").pop();
                        if (e === "pdf") return "application-pdf";
                        if (/^(dwg|dxf|dwf|dwfx|rvt|rfa|ifc|skp|pln|dgn|3dm)$/.test(e)) return "image-vnd.dwg";
                        if (/^(jpe?g|png|gif|webp|heic|tiff?|bmp|svg|psd)$/.test(e)) return "image-x-generic";
                        if (/^(docx?|odt|rtf|pages)$/.test(e)) return "x-office-document";
                        if (/^(xls[xm]?|csv|ods)$/.test(e)) return "x-office-spreadsheet";
                        if (/^(pptx?|odp)$/.test(e)) return "x-office-presentation";
                        if (/^(mp4|mov|mkv|avi|webm|m4v)$/.test(e)) return "video-x-generic";
                        if (/^(mp3|wav|m4a|flac)$/.test(e)) return "audio-x-generic";
                        if (/^(zip|7z|rar|gz|tar|xz|zst)$/.test(e)) return "package-x-generic";
                        return "text-x-generic";
                    }
                    function run(i: int): void {
                        const r = rows[i];
                        if (!r) return;
                        if (r.path) view.launcher.openFile(r.path);
                        else if (found.model) { found.model.trigger(r.row, "", null); view.launcher.close(); }
                    }
                    delegate: Column {
                        id: hit
                        required property int index
                        required property var modelData
                        width: ListView.view.width - view.unit
                        PC.Label { visible: !!hit.modelData.title; text: hit.modelData.title ?? ""; opacity: 0.7; topPadding: hit.index ? 12 : 0; bottomPadding: 4; leftPadding: 6 }
                        PC.ItemDelegate {
                            width: parent.width
                            highlighted: hit.ListView.isCurrentItem
                            contentItem: RowLayout {
                                spacing: 12
                                Kirigami.Icon { source: hit.modelData.icon; Layout.preferredWidth: 32; Layout.preferredHeight: 32 }
                                PC.Label { text: hit.modelData.name; textFormat: Text.PlainText; elide: Text.ElideMiddle; Layout.fillWidth: true; Layout.preferredWidth: 3 }
                                PC.Label { text: hit.modelData.note; textFormat: Text.PlainText; opacity: 0.6; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignRight; Layout.fillWidth: true; Layout.preferredWidth: 2 }
                                Kirigami.Icon { visible: !!hit.modelData.cloud; source: "cloudstatus"; fallback: "folder-cloud"; Layout.preferredWidth: 16; Layout.preferredHeight: 16; opacity: 0.6 }
                            }
                            onClicked: results.run(hit.index)
                            TapHandler {
                                acceptedButtons: Qt.RightButton
                                onTapped: point => {
                                    if (hit.modelData.path) menu.forFile(hit.modelData.path, parent, point.position.x, point.position.y);
                                    else if (/\.desktop$/.test(hit.modelData.app)) menu.forApp(hit.modelData.app, parent, point.position.x, point.position.y);
                                }
                            }
                        }
                    }
                    PC.Label { anchors.centerIn: parent; visible: results.count === 0 && !merge.running; opacity: 0.6; text: view.launcher.looking ? "Searching…" : "Nothing found" }
                }
            }
            // Scrolling on past the end of the pins opens All apps; scrolling up past its top goes back. The scroll has to
            // start at the edge, so a fast one through a long page stops there. It only watches: the pages still scroll.
            Item {
                anchors.fill: parent
                z: 5
                WheelHandler {
                    target: null
                    blocking: false
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property double last: 0
                    property int way: 0          // the edge this scroll started at: -1 the end of the pins, 1 the top of All apps
                    property real sum: 0
                    onWheel: event => {
                        const d = event.angleDelta.y || event.pixelDelta.y, now = Date.now(), starts = now - last > 250;
                        last = now;
                        if (starts) {
                            const idle = !view.searching && !view.letters && view.folder < 0 && !sheet.visible && pinGrid.dragIndex < 0;
                            sum = 0;
                            way = !idle ? 0 : view.allApps ? (allList.atYBeginning ? 1 : 0) : pinnedPage.atYEnd ? -1 : 0;
                        }
                        if (!way || d * way <= 0) return;
                        sum += Math.abs(d);
                        if (sum < 60) return;                // half a wheel click: a brush of the touchpad is not enough
                        way = 0;
                        if (!view.allApps) allList.positionViewAtBeginning();
                        view.allApps = !view.allApps;
                    }
                }
            }
            // Open folder
            MouseArea {
                anchors.fill: parent
                visible: !!view.openEntry && pinnedPage.visible
                onClicked: view.folder = -1
            }
            Rectangle {
                id: panel
                visible: pinnedPage.visible && scale > 0.5
                anchors.centerIn: parent
                // As wide as its apps need. The count stays while the folder fades out.
                property int count: 0
                readonly property var apps: view.openEntry ? view.openEntry.apps : null
                onAppsChanged: if (apps) count = apps.length
                readonly property real room: Math.min(parent.width * 0.86, view.unit * 36) - 20
                readonly property int most: Math.max(3, Math.floor(room / 118))
                readonly property int columns: Logic.balancedColumns(count, most)
                width: Math.min(room, Math.max(view.unit * 15, columns * room / most)) + 20
                height: Math.min(parent.height * 0.92, title.height + inner.implicitHeight + 44)
                scale: view.openEntry ? 1 : 0.5
                opacity: view.openEntry ? 1 : 0
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                radius: 24
                color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.textColor, 0.08))
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
                MouseArea { anchors.fill: parent }

                PC.TextField {
                    id: title
                    anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                    text: view.openEntry ? view.openEntry.name : ""
                    horizontalAlignment: Text.AlignHCenter
                    font.bold: true
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                    background: Rectangle { radius: 6; color: title.activeFocus || nameHover.hovered ? Qt.alpha(Kirigami.Theme.textColor, 0.08) : "transparent" }
                    HoverHandler { id: nameHover }
                    onTextEdited: view.draftName = { folder: view.folder, text: text }
                    onEditingFinished: view.keepName()
                }
                Flickable {
                    id: innerPage
                    anchors { top: title.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                    contentHeight: inner.height
                    acceptedButtons: Qt.NoButton
                    clip: inner.dragIndex < 0
                    PinGrid {
                        id: inner
                        width: innerPage.width
                        height: implicitHeight
                        columns: panel.columns
                        centerLastRow: true
                        cellHeight: 128
                        iconSize: 50
                        grouping: false
                        entries: view.openEntry ? view.openEntry.apps.map(id => ({ id: id })) : []
                        lookup: pinGrid.lookup
                        iconComponent: appIcon
                        textColor: pinGrid.textColor
                        accentColor: pinGrid.accentColor
                        hoverColor: pinGrid.hoverColor
                        plateColor: pinGrid.plateColor
                        onLaunch: id => view.launcher.launch(id)
                        onMenuRequested: (i, x, y) => menu.forApp(entries[i].id, this, x, y)
                        onMoved: (from, at) => { view.keepName(); view.launcher.setPins(Logic.moveInside(view.launcher.pins, view.folder, from, at)); }
                        onDraggedOut: id => { const f = view.folder; view.folder = -1; view.launcher.setPins(Logic.takeOut(view.launcher.pins, f, id)); }
                    }
                }
            }
        }

        RowLayout {
            id: footer
            Layout.fillWidth: true
            // Avatar's left edge under the search glyph's left edge (the glyph is 14 px wide, centred); power glyph mirrors it
            Layout.leftMargin: search.height / 2 - 7
            Layout.rightMargin: (search.height - shutDown.width) / 2
            Item {
                id: avatar
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                Kirigami.ShadowedImage { id: face; anchors.fill: parent; radius: width / 2; source: view.launcher.user.faceIconUrl; visible: status === Image.Ready; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(104, 104) }
                Kirigami.Icon { anchors.fill: parent; source: "user-identity"; visible: !face.visible }
                // Click the picture for the menu's settings
                Rectangle { anchors.fill: parent; anchors.margins: -4; radius: width / 2; color: "transparent"; border.width: 2; border.color: Kirigami.Theme.highlightColor; visible: avatarMouse.containsMouse }
                MouseArea {
                    id: avatarMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: view.launcher.openSettings()
                    Accessible.role: Accessible.Button
                    Accessible.name: "Menu settings"
                }
            }
            PC.Label { text: view.launcher.user.fullName || view.launcher.user.loginName; Layout.fillWidth: true; Layout.leftMargin: 6; elide: Text.ElideRight }
            component Power: PC.ToolButton {
                display: PC.AbstractButton.IconOnly
                PC.ToolTip.text: text
                PC.ToolTip.visible: hovered
                PC.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            Power { text: "System Settings"; icon.name: "configure"; onClicked: view.launcher.launch("systemsettings.desktop") }
            Power { text: "Lock"; icon.name: "system-lock-screen"; onClicked: { view.launcher.close(); view.launcher.session.lock(); } }
            Power { text: "Sleep"; icon.name: "system-suspend"; visible: view.launcher.session.canSuspend; onClicked: { view.launcher.close(); view.launcher.session.suspend(); } }
            Power { text: "Log out"; icon.name: "system-log-out"; onClicked: { view.launcher.close(); view.launcher.session.requestLogout(); } }
            Power { text: "Restart"; icon.name: "system-reboot"; onClicked: { view.launcher.close(); view.launcher.session.requestReboot(); } }
            Power { id: shutDown; text: "Shut down"; icon.name: "system-shutdown"; onClicked: { view.launcher.close(); view.launcher.session.requestShutdown(); } }
        }
    }

    // Resize: two free edges and the corner between them. The corner shows a faint arc.
    component Grip: MouseArea {
        property int edges
        hoverEnabled: true
        preventStealing: true
        onPressed: mouse => view.resizeStarted(this, mouse.x, mouse.y)
        onPositionChanged: mouse => { if (pressed) view.resizeMoved(this, mouse.x, mouse.y, edges); }
        onReleased: mouse => { view.resizeMoved(this, mouse.x, mouse.y, edges); view.resizeEnded(); }
        onCanceled: view.resizeEnded()
    }
    readonly property bool gripLeft: freeEdges & Qt.LeftEdge
    readonly property bool gripTop: freeEdges & Qt.TopEdge
    Grip {
        edges: view.freeEdges & (Qt.LeftEdge | Qt.RightEdge)
        cursorShape: Qt.SizeHorCursor
        x: view.gripLeft ? 0 : view.width - width
        width: view.margin + 6; height: view.height
    }
    Grip {
        edges: view.freeEdges & (Qt.TopEdge | Qt.BottomEdge)
        cursorShape: Qt.SizeVerCursor
        y: view.gripTop ? 0 : view.height - height
        width: view.width; height: view.margin + 6
    }
    Grip {
        id: cornerGrip
        edges: view.freeEdges
        cursorShape: view.gripLeft === view.gripTop ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        x: view.gripLeft ? 0 : view.width - width
        y: view.gripTop ? 0 : view.height - height
        width: view.margin + 32; height: width
        Item {
            clip: true
            width: view.corner; height: width
            x: view.gripLeft ? view.margin : parent.width - view.margin - width
            y: view.gripTop ? view.margin : parent.height - view.margin - height
            Rectangle {
                x: view.gripLeft ? 0 : parent.width - width
                y: view.gripTop ? 0 : parent.height - height
                width: view.corner * 3; height: width
                radius: view.corner
                color: "transparent"
                border.width: 3
                border.color: cornerGrip.containsMouse || cornerGrip.pressed ? Kirigami.Theme.highlightColor : Qt.alpha(Kirigami.Theme.textColor, 0.35)
            }
        }
    }

    // A small list drawn inside the window: right-click choices and the search filter
    MouseArea {
        id: sheet
        property var items: []
        property point at
        property bool toLeft: false
        anchors.fill: parent
        visible: false
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onClicked: close()
        onWheel: close()
        function show(list, item, x, y, leftwards = false) { items = list; toLeft = leftwards; at = item.mapToItem(view, x, y); visible = true; }
        function close() { visible = false; search.forceActiveFocus(); }
        Kirigami.ShadowedRectangle {
            readonly property int edge: view.margin + 8
            width: Math.max(180, choices.implicitWidth + 12)
            height: choices.implicitHeight + 12
            x: Math.max(edge, Math.min(sheet.toLeft ? sheet.at.x - width : sheet.at.x, view.width - edge - width))
            y: Math.max(edge, Math.min(sheet.at.y, view.height - edge - height))
            radius: 12
            color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.textColor, 0.08))
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.18)
            shadow.size: 16
            shadow.color: "#90000000"
            shadow.yOffset: 3
            ColumnLayout {
                id: choices
                x: 6; y: 6
                width: parent.width - 12
                spacing: 0
                Repeater {
                    model: sheet.items
                    delegate: MouseArea {
                        id: choice
                        required property var modelData
                        Layout.fillWidth: true
                        implicitWidth: line.implicitWidth + 24
                        implicitHeight: 34
                        hoverEnabled: true
                        onClicked: { const run = modelData.run; sheet.close(); run(); }
                        Rectangle { anchors.fill: parent; radius: 7; color: Qt.alpha(Kirigami.Theme.textColor, choice.containsMouse ? 0.12 : 0) }
                        RowLayout {
                            id: line
                            anchors { fill: parent; leftMargin: 10; rightMargin: 14 }
                            spacing: 10
                            Kirigami.Icon { source: choice.modelData.icon ?? (choice.modelData.checked ? "checkmark" : ""); Layout.preferredWidth: 16; Layout.preferredHeight: 16 }
                            PC.Label { text: choice.modelData.text; Layout.fillWidth: true; font.bold: !!choice.modelData.checked }
                        }
                    }
                }
            }
        }
    }
}
