// Кнопка действия (сон, гибернация, смена пользователя) в терминальном стиле.
import QtQuick
import QtQuick.Controls as QQC2

QQC2.AbstractButton {
    id: b
    property string label: ""
    readonly property bool lit: hovered || activeFocus
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    implicitWidth: Math.max(170, t.implicitWidth + 40)
    implicitHeight: 42

    background: Rectangle {
        radius: 6
        color: b.down ? "#3056e0" : b.lit ? Qt.rgba(0.41, 0.6, 0.97, 0.22) : Qt.rgba(0.02, 0.04, 0.14, 0.55)
        border.width: 1
        border.color: b.lit ? "#8eb4fb" : Qt.rgba(0.41, 0.6, 0.97, 0.4)
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    contentItem: Text {
        id: t
        text: "› " + b.label + (b.lit ? "_" : " ")
        font.family: "FiraCode Nerd Font Mono"
        font.pixelSize: 15
        color: b.lit ? "#e3ebff" : "#8ea3d6"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    Keys.onEnterPressed: clicked()
    Keys.onReturnPressed: clicked()
}
