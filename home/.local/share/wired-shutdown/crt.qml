// Эффект «выключение ЭЛТ» поверх всего экрана: вспышка, изображение схлопывается в светящуюся полоску,
// полоска — в точку, точка гаснет. Запускается службой wired-shutdown перед выключением ПК.
// qml crt.qml -- --test — тестовый режим: через 2 с окно закрывается само.
import QtQuick
import QtQuick.Window
import QtMultimedia
import org.kde.layershell as LS

Window {
    id: win
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    width: Screen.width; height: Screen.height

    LS.Window.scope: "wired-crt"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: LS.Window.AnchorTop | LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone

    readonly property real sw: width
    readonly property real sh: height
    property real gap: sh          // высота ещё видимой полосы изображения
    property real lineW: sw
    property real lineA: 0
    property real dotA: 0

    SoundEffect { id: snd; source: Qt.resolvedUrl("poweroff.wav"); volume: 1.0 }

    // шторки сверху и снизу съезжаются к центру
    Rectangle { x: 0; y: 0; width: win.sw; height: (win.sh - win.gap) / 2; color: "black" }
    Rectangle { x: 0; y: (win.sh + win.gap) / 2; width: win.sw; height: (win.sh - win.gap) / 2 + 1; color: "black" }
    // вспышка по всему ещё видимому изображению
    Rectangle { id: flash; x: 0; y: (win.sh - win.gap) / 2; width: win.sw; height: win.gap; color: "#dce6ff"; opacity: 0 }
    // светящаяся полоска → точка
    Rectangle {
        x: (win.sw - win.lineW) / 2; y: win.sh / 2 - 12; width: win.lineW; height: 24; radius: 12
        opacity: win.lineA * 0.35; color: "#6898f7"
    }
    Rectangle {
        x: (win.sw - win.lineW) / 2; y: win.sh / 2 - 1.5; width: win.lineW; height: 3; radius: 1.5
        opacity: win.lineA; color: "#e6eeff"
    }
    Rectangle {
        width: 14; height: 14; radius: 7; x: win.sw / 2 - 7; y: win.sh / 2 - 7
        color: "#e6eeff"; opacity: win.dotA
        Rectangle { anchors.centerIn: parent; width: 48; height: 48; radius: 24; color: "#6898f7"; opacity: 0.3; z: -1 }
    }

    SequentialAnimation {
        id: anim
        ScriptAction { script: snd.play() }
        NumberAnimation { target: flash; property: "opacity"; to: 0.35; duration: 50 }
        ParallelAnimation {
            NumberAnimation { target: flash; property: "opacity"; to: 0.9; duration: 300 }
            NumberAnimation { target: win; property: "gap"; to: 3; duration: 300; easing.type: Easing.InCubic }
            NumberAnimation { target: win; property: "lineA"; to: 1; duration: 300; easing.type: Easing.InQuad }
        }
        PropertyAction { target: flash; property: "opacity"; value: 0 }
        PropertyAction { target: win; property: "gap"; value: 0 }
        NumberAnimation { target: win; property: "lineW"; to: 10; duration: 280; easing.type: Easing.InCubic }
        ParallelAnimation {
            NumberAnimation { target: win; property: "lineA"; to: 0; duration: 80 }
            NumberAnimation { target: win; property: "dotA"; to: 1; duration: 80 }
        }
        NumberAnimation { target: win; property: "dotA"; to: 0; duration: 650; easing.type: Easing.InQuad }
    }
    // ждём, пока окно реально появится и звук загрузится
    Timer { interval: 120; running: true; onTriggered: anim.start() }
    Timer { interval: 2000; running: Qt.application.arguments.indexOf("--test") >= 0 || false; onTriggered: Qt.quit() }
}
