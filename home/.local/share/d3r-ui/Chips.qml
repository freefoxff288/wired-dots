// выбор одного из списка: options = [[значение, подпись]]
import QtQuick
Row {
    id: ch
    property var options: []
    property var value
    signal picked(var v)
    spacing: 4
    Repeater {
        model: ch.options
        Rectangle {
            required property var modelData
            readonly property bool on: ch.value === modelData[0]
            width: ct.implicitWidth + 14; height: 22; radius: 4
            color: on ? Qt.alpha(Theme.sel, 0.6) : cm.containsMouse ? Qt.alpha(Theme.btn, 0.9) : Qt.alpha(Theme.head, 0.9)
            border.width: 1; border.color: Qt.alpha(Theme.acc, on ? 0.7 : 0.25)
            Label { id: ct; anchors.centerIn: parent; font.pixelSize: Theme.size - 2; color: parent.on ? Theme.light : Theme.text; text: parent.modelData[1] }
            MouseArea { id: cm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ch.picked(parent.modelData[0]) }
        }
    }
}
