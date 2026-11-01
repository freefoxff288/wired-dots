// Wired Live — обои с живыми помехами (шейдер на видеокарте). Картинка — из настройки Image.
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

    // ход времени (зерно, полоса); когда рабочий стол не виден — Plasma всё равно рисует, так что fps держим низким
    Timer {
        interval: Math.round(1000 / Math.max(1, root.configuration.Fps || 20)); running: fx.visible; repeat: true
        onTriggered: fx.time += interval / 1000
    }

    // редкий глитч
    Timer {
        id: glitchTimer
        interval: 10000 + Math.random() * 15000; running: fx.visible; repeat: true
        onTriggered: { interval = 10000 + Math.random() * 15000; fx.seed = Math.random() * 100; glitchAnim.restart(); }
    }
    SequentialAnimation {
        id: glitchAnim
        NumberAnimation { target: fx; property: "glitch"; to: 1; duration: 60 }
        ScriptAction { script: fx.seed = Math.random() * 100 }
        NumberAnimation { target: fx; property: "glitch"; to: 0.6; duration: 80 }
        ScriptAction { script: fx.seed = Math.random() * 100 }
        NumberAnimation { target: fx; property: "glitch"; to: 0; duration: 140 }
    }

    // мигание проводов
    Timer {
        interval: 4000 + Math.random() * 6000; running: fx.visible; repeat: true
        onTriggered: { interval = 4000 + Math.random() * 6000; flashAnim.restart(); }
    }
    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: fx; property: "flash"; to: 1; duration: 70 }
        NumberAnimation { target: fx; property: "flash"; to: 0.2; duration: 60 }
        NumberAnimation { target: fx; property: "flash"; to: 0.8; duration: 50 }
        NumberAnimation { target: fx; property: "flash"; to: 0; duration: 500; easing.type: Easing.OutQuad }
    }
}
