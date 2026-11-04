// кнопка-значок (заголовки, панели инструментов); tip — подсказка через 0,6 с
import QtQuick
Rectangle {
    id: hb
    property string glyph
    property string tip
    property bool on: false
    property color tint: Theme.light
    signal clicked()
    width: 28; height: 24; radius: 5
    color: on ? Qt.alpha(Theme.sel, 0.4) : m.containsMouse ? Qt.alpha(Theme.head, 0.95) : "transparent"
    Behavior on color { ColorAnimation { duration: 120 } }
    Label { anchors.centerIn: parent; font.pixelSize: 14; text: hb.glyph; color: hb.on || m.containsMouse ? hb.tint : Theme.dim
            scale: m.pressed ? 0.85 : 1; Behavior on scale { NumberAnimation { duration: 90 } } }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; onClicked: hb.clicked() }
    Rectangle {
        z: 100; visible: opacity > 0; opacity: m.containsMouse && hb.tip && delay.done ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        y: hb.height + 6; x: Math.min(0, -width / 2 + hb.width / 2)
        width: tt.implicitWidth + 20; height: tt.implicitHeight + 12; radius: 6
        color: Qt.alpha(Theme.head, 0.97); border.width: 1; border.color: Qt.alpha(Theme.acc, 0.5)
        Label { id: tt; x: 10; y: 6; font.pixelSize: 12; text: hb.tip }
    }
    Timer { id: delay; property bool done: false; interval: 600; running: m.containsMouse; onRunningChanged: if (!running) done = false; onTriggered: done = true }
}
