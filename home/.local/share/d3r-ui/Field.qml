// поле ввода; password — звёздочки
import QtQuick
Rectangle {
    id: fd
    property alias input: ti
    property alias text: ti.text
    property string hint
    property bool password: false
    signal accepted()
    signal escaped()
    implicitHeight: 30; implicitWidth: 200; radius: 6
    color: Qt.alpha(Theme.head, 0.9)
    border.width: 1; border.color: Qt.alpha(Theme.acc, ti.activeFocus ? 0.75 : 0.25)
    Behavior on border.color { ColorAnimation { duration: 150 } }
    TextInput {
        id: ti
        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter; clip: true
        font.family: Theme.mono; font.pixelSize: Theme.size; color: Theme.text
        echoMode: fd.password ? TextInput.Password : TextInput.Normal
        selectionColor: Theme.sel; selectedTextColor: Theme.text; selectByMouse: true
        onAccepted: fd.accepted()
        Keys.onEscapePressed: fd.escaped()
        Label { visible: !ti.text; anchors.verticalCenter: parent.verticalCenter; font: ti.font; color: Theme.faint; text: fd.hint }
    }
}
