import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5
import org.kde.plasma.private.volume

// Значок звука на панели вместо стандартного: открывает Wired Mixer (Meta+S).
PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    readonly property var sink: PreferredDevice.sink
    readonly property real frac: sink ? Math.min(1, sink.volume / 65536) : 0
    readonly property bool muted: !sink || sink.muted
    toolTipMainText: "Звук: " + (muted ? "выкл" : Math.round(frac * 100) + "%")
    toolTipSubText: sink ? sink.description : ""

    P5.DataSource { id: exec; engine: "executable"; onNewData: (src) => disconnectSource(src) }

    fullRepresentation: Item {
        Layout.preferredWidth: 30
        Layout.minimumWidth: 30
        Text {
            anchors.centerIn: parent
            font.family: "FiraCode Nerd Font Mono"; font.pixelSize: 20
            color: root.muted ? "#e8607e" : ma.containsMouse ? "#8eb4fb" : "#c5dafd"
            text: root.muted ? "󰝟" : root.frac > 0.5 ? "󰕾" : root.frac > 0 ? "󰖀" : "󰕿"
        }
        Rectangle {   // тонкая полоска уровня под значком
            anchors.bottom: parent.bottom; anchors.bottomMargin: 6; x: 5
            width: (parent.width - 10) * root.frac; height: 2; radius: 1
            color: root.muted ? "#3a4f8c" : "#6898f7"
        }
        MouseArea {
            id: ma
            anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: m => {
                if (m.button === Qt.MiddleButton) { if (root.sink) root.sink.muted = !root.sink.muted; }
                else exec.connectSource("systemctl --user start wired-mixer-toggle.service");
            }
            onWheel: w => {
                if (!root.sink) return;
                const v = root.sink.volume + (w.angleDelta.y > 0 ? 1 : -1) * 0.05 * 65536;
                root.sink.volume = Math.max(0, Math.min(65536, v)); root.sink.muted = false;
            }
        }
    }
}
