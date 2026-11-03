// Wired Live — обои в стиле Wired: строки развёртки и зерно (шейдер на видеокарте), без анимации. Картинка — из настройки Image.
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: root
    readonly property string img: root.configuration.Image || ""

    Rectangle { anchors.fill: parent; color: "#050b24" }

    Image {
        id: pic
        anchors.fill: parent
        source: root.img
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize: Qt.size(root.width, root.height)
        visible: false
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: pic.status === Image.Ready
        property variant source: pic
        property real time: 0
        property real glitch: 0
        property real seed: 1
        property real flash: 0
        property size res: Qt.size(width, height)
        fragmentShader: Qt.resolvedUrl("../shaders/wired.frag.qsb")
    }

    // анимации (полоса, мигание проводов, глитч) убраны: обои статичные — строки развёртки и зерно остаются
}
