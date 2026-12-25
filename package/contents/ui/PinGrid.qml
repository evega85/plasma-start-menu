import QtQuick
import "logic.js" as Logic

// A grid of apps and folders. Drag to reorder; hold an app over the middle of another to group them.
Item {
    id: grid

    property var entries: []
    property var lookup: id => ({ name: id, icon: "" })
    property Component iconComponent
    property int columns: 6
    property real cellHeight: 94
    property int iconSize: 38
    property bool grouping: true      // off inside an open folder
    property bool centerLastRow: false
    property color textColor: "white"
    property color hoverColor: "#22ffffff"
    property color plateColor: "#1affffff"
    property color accentColor: "#3daee9"

    readonly property real cellWidth: width / columns
    property int dragIndex: -1
    property int groupTarget: -1
    property int insertAt: -1
    property bool outside: false

    signal launch(string id)
    signal openFolder(int index)
    signal menuRequested(int index, real x, real y)
    signal grouped(int from, int onto)
    signal moved(int from, int at)
    signal draggedOut(string id)

    implicitHeight: Math.max(1, Math.ceil(entries.length / columns)) * cellHeight

    // How far a row that is not full moves in, to sit in the middle
    function rowShift(row: int): real {
        const count = entries.length - row * columns;
        return centerLastRow && count > 0 && count < columns ? (columns - count) * cellWidth / 2 : 0;
    }

    function track(x: real, y: real): void {
        const n = entries.length;
        outside = x < -16 || y < -16 || x > width + 16 || y > height + 16;
        const row = Math.max(0, Math.floor(y / cellHeight));
        const inRow = x - rowShift(row);
        const col = Math.max(0, Math.min(columns - 1, Math.floor(inRow / cellWidth)));
        const i = row * columns + col;
        const across = inRow / cellWidth - col;
        groupTarget = -1;
        insertAt = -1;
        if (outside && !grouping) return;
        if (i >= n) insertAt = n;
        else if (grouping && across > 0.22 && across < 0.78 && Logic.canGroup(entries, dragIndex, i)) groupTarget = i;
        else insertAt = across < 0.5 ? i : i + 1;
    }

    function drop(): void {
        const from = dragIndex, onto = groupTarget, at = insertAt, out = outside, entry = entries[from];
        dragIndex = -1; groupTarget = -1; insertAt = -1; outside = false;
        if (!entry) return;
        if (onto >= 0) grouped(from, onto);
        else if (out && !grouping) draggedOut(entry.id);
        else if (at >= 0 && at !== from && at !== from + 1) moved(from, at);
    }

    // Where a reordered app will land
    Rectangle {
        visible: grid.insertAt >= 0 && grid.insertAt !== grid.dragIndex && grid.insertAt !== grid.dragIndex + 1
        readonly property bool atEnd: grid.insertAt > 0 && grid.insertAt % grid.columns === 0 && grid.insertAt === grid.entries.length
        readonly property int slot: atEnd ? grid.insertAt - 1 : grid.insertAt
        x: (slot % grid.columns + (atEnd ? 1 : 0)) * grid.cellWidth - 1 + grid.rowShift(Math.floor(slot / grid.columns))
        y: Math.floor(slot / grid.columns) * grid.cellHeight + 10
        width: 3; height: grid.cellHeight - 20
        color: grid.accentColor
    }

    Repeater {
        model: grid.entries
        delegate: Item {
            id: tile
            required property int index
            required property var modelData
            objectName: "tile" + index
            readonly property bool folder: Logic.isFolder(modelData)
            readonly property var info: folder ? null : grid.lookup(modelData.id)
            readonly property bool dragging: grid.dragIndex === index
            readonly property bool target: grid.groupTarget === index

            x: (index % grid.columns) * grid.cellWidth + grid.rowShift(Math.floor(index / grid.columns))
            y: Math.floor(index / grid.columns) * grid.cellHeight
            width: grid.cellWidth
            height: grid.cellHeight
            z: dragging ? 10 : 0

            Item {
                id: body
                width: parent.width
                height: parent.height
                x: tile.dragging ? drag.activeTranslation.x : 0
                y: tile.dragging ? drag.activeTranslation.y : 0
                opacity: tile.dragging ? 0.8 : 1

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: 11
                    color: tile.target ? "transparent" : grid.hoverColor
                    visible: tile.target || (hover.hovered && grid.dragIndex < 0)
                    border.width: tile.target ? 2 : 0
                    border.color: grid.accentColor
                }

                Item {
                    id: picture
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 11
                    width: grid.iconSize + 6; height: width
                    scale: tile.target ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }

                    Loader {
                        anchors.centerIn: parent
                        width: grid.iconSize; height: width
                        active: !tile.folder
                        sourceComponent: grid.iconComponent
                        onLoaded: item.source = Qt.binding(() => tile.info ? tile.info.icon : "")
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: tile.folder
                        radius: 12
                        color: grid.plateColor
                        Grid {
                            anchors.centerIn: parent
                            columns: 2; spacing: 3
                            Repeater {
                                model: tile.folder ? tile.modelData.apps.slice(0, 4) : []
                                delegate: Loader {
                                    required property string modelData
                                    width: Math.floor((grid.iconSize - 4) / 2); height: width
                                    sourceComponent: grid.iconComponent
                                    onLoaded: item.source = Qt.binding(() => grid.lookup(modelData).icon)
                                }
                            }
                        }
                    }
                }
                Text {
                    anchors { left: parent.left; right: parent.right; top: picture.bottom; topMargin: 4; leftMargin: 5; rightMargin: 5 }
                    text: tile.folder ? tile.modelData.name : tile.info.name
                    color: grid.textColor
                    font.pointSize: Qt.application.font.pointSize * (grid.iconSize > 40 ? 1.05 : 0.9)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            HoverHandler { id: hover }
            TapHandler {
                onTapped: tile.folder ? grid.openFolder(tile.index) : grid.launch(tile.modelData.id)
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: point => { const p = tile.mapToItem(grid, point.position.x, point.position.y); grid.menuRequested(tile.index, p.x, p.y); }
            }
            DragHandler {
                id: drag
                target: null
                acceptedButtons: Qt.LeftButton
                onActiveChanged: {
                    if (active) grid.dragIndex = tile.index;
                    else if (grid.dragIndex === tile.index) Qt.callLater(grid.drop);
                }
                onCentroidChanged: {
                    if (!active) return;
                    const p = tile.mapToItem(grid, centroid.position.x, centroid.position.y);
                    grid.track(p.x, p.y);
                }
            }
        }
    }
}
