// всплывающая панель: появляется с лёгким увеличением, клики не проваливаются под неё
import QtQuick
Rectangle {
    id: pp
    property bool open: false
    default property alias content: inner.data
    visible: opacity > 0.01
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.96
    Behavior on opacity { NumberAnimation { duration: 140 } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    radius: 9; z: 50
    color: Qt.alpha(Theme.bg, 0.98)
    border.width: 1; border.color: Qt.alpha(Theme.acc, 0.5)
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: w => w.accepted = true }
    Item { id: inner; anchors.fill: parent; anchors.margins: 14 }
}
