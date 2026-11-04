import QtQuick
Rectangle {
    id: tg
    property bool checked
    signal toggled(bool v)
    width: 34; height: 16; radius: 8
    color: checked ? Qt.alpha(Theme.sel, 0.8) : Qt.alpha(Theme.head, 0.95)
    border.width: 1; border.color: Qt.alpha(Theme.acc, 0.4)
    Rectangle { width: 10; height: 10; radius: 5; y: 3; x: tg.checked ? 21 : 3; color: tg.checked ? Theme.text : Theme.dim
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } } }
    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: tg.toggled(!tg.checked) }
}
