// «сигнальная» полоса с делениями (как громкость в Mixer): value 0…1, moved(v) при перетаскивании и колесе
import QtQuick
Item {
    id: s
    property real value
    signal moved(real v)
    implicitWidth: 200; implicitHeight: 18
    Rectangle { y: 8; width: parent.width; height: 2; color: Qt.alpha(Theme.acc, 0.2) }
    Repeater { model: 21
        Rectangle { x: index * (s.width - 1) / 20; y: 5; width: 1; height: 8; color: Qt.alpha(Theme.acc, 0.25) } }
    Rectangle { y: 7; width: s.width * s.value; height: 4; radius: 2; color: Theme.acc }
    Rectangle { x: s.width * s.value - 6; y: 3; width: 12; height: 12; radius: 6; color: Theme.text; border.width: 3; border.color: Qt.alpha(Theme.acc, 0.5) }
    MouseArea {
        anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor
        function set(x) { s.moved(Math.max(0, Math.min(1, x / s.width))); }
        onPressed: m => set(m.x - 6)
        onPositionChanged: m => { if (pressed) set(m.x - 6) }
        onWheel: w => s.moved(Math.max(0, Math.min(1, s.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
