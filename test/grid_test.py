"""Drags apps with a simulated mouse, offscreen. Run with a Python that has PySide6."""
import os, sys, json
os.environ['QT_QPA_PLATFORM'] = 'offscreen'
from pathlib import Path
from PySide6.QtCore import QUrl, QPoint, Qt
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView
from PySide6.QtTest import QTest
ui = Path(__file__).resolve().parent.parent / 'package/contents/ui'
app = QGuiApplication([])
h = Path(sys.argv[1]) / 'Harness.qml'
h.write_text('''import QtQuick
import "%s"
Rectangle { id: r; width: 600; height: 400; color: "#2a2e32"; property string log: ""; property bool grp: true; property int gh: 400
 property var list: [{id:"a"},{id:"b"},{id:"c"},{name:"F",apps:["x","y"]},{id:"d"},{id:"e"},{id:"g"}]
 Component { id: ic; Rectangle { property var source; anchors.fill: parent; color: "steelblue" } }
 Flickable { anchors.fill: parent; contentHeight: 700; acceptedButtons: Qt.NoButton
 PinGrid { id: g; objectName: "g"; width: 600; height: r.gh; grouping: r.grp; entries: r.list; iconComponent: ic; lookup: id => ({name:id,icon:id})
  onLaunch: id => r.log += "launch " + id; onOpenFolder: i => r.log += "open " + i; onMenuRequested: i => r.log += "menu " + i
  onGrouped: (f,o) => r.log += "group " + f + ">" + o; onMoved: (f,a) => r.log += "move " + f + "@" + a; onDraggedOut: id => r.log += "out " + id } } }''' % ui.as_uri())
v = QQuickView(); v.setSource(QUrl.fromLocalFile(str(h))); assert v.status() == QQuickView.Status.Ready, v.errors()
v.show(); QTest.qWait(80); root = v.rootObject()
def c(i, dx=0): return QPoint(int(i % 6 * 100 + 50 + dx), int(i // 6 * 94 + 40))
def result(): QTest.qWait(30); s = root.property('log'); root.setProperty('log', ''); return s
def drag(a, b, shot=None):
    QTest.mousePress(v, Qt.LeftButton, Qt.NoModifier, a)
    for k in range(1, 13): QTest.mouseMove(v, a + (b - a) * k / 12, 5)
    if shot: v.grabWindow().save(shot)
    QTest.mouseRelease(v, Qt.LeftButton, Qt.NoModifier, b); return result()
def check(got, want): print('ok ' if got == want else 'BAD', want, '|', got); check.bad += got != want
check.bad = 0
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, c(1)); check(result(), 'launch b')
QTest.mouseClick(v, Qt.LeftButton, Qt.NoModifier, c(3)); check(result(), 'open 3')
QTest.mouseClick(v, Qt.RightButton, Qt.NoModifier, c(2)); check(result(), 'menu 2')
check(drag(c(0), c(2), sys.argv[1] + '/group.png'), 'group 0>2')
check(drag(c(4), c(3)), 'group 4>3')
check(drag(c(0), c(2, 45)), 'move 0@3')
check(drag(c(3), c(0)), 'move 3@1')
check(drag(c(0), c(9)), 'move 0@7')
check(drag(c(6), c(0, -45)), 'move 6@0')
check(drag(c(1), c(1, 40)), '')
root.setProperty('grp', False)
check(drag(c(0), QPoint(300, 390)), 'move 0@7'); 
root.setProperty('gh', 200)
check(drag(c(0), QPoint(300, 330)), 'out a')
check(drag(c(0), c(2, 45)), 'move 0@3')
sys.exit(check.bad)
