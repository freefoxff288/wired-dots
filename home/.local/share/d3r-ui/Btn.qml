// кнопка с текстом; accent — главная кнопка
import QtQuick
Rectangle {
    id: bt
    property string label
    property bool accent: false
    signal clicked()
    implicitWidth: btt.implicitWidth + 24; implicitHeight: 30; radius: 6
    color: accent ? (m.containsMouse ? Theme.acc : Qt.alpha(Theme.sel, 0.85)) : m.containsMouse ? Qt.alpha(Theme.btn, 0.95) : Qt.alpha(Theme.head, 0.9)
    border.width: 1; border.color: Qt.alpha(Theme.acc, m.containsMouse ? 0.8 : 0.35)
    opacity: enabled ? 1 : 0.4
    Behavior on color { ColorAnimation { duration: 120 } }
    scale: m.pressed ? 0.96 : 1; Behavior on scale { NumberAnimation { duration: 90 } }
    Label { id: btt; anchors.centerIn: parent; text: bt.label }
    MouseArea { id: m; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bt.clicked() }
}
