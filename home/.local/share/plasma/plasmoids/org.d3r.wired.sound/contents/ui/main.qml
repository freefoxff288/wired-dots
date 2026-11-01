import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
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
        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2
        Layout.minimumWidth: Layout.preferredWidth
        Kirigami.Icon {   // та же иконка из темы и тот же размер, что у значков трея
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium; height: width
            active: ma.containsMouse
            source: AudioIcon.forVolume(Math.round(root.frac * 100), root.muted, "audio-volume")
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
