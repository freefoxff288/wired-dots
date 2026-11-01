// Wired-события, одно окно на событие:
//   -- shot                  глитч-вспышка после скриншота
//   -- node "<имя>"          плашка «NEW NODE» при подключении устройства
//   -- reveal <файл-сигнал>  после входа: прозрачно ждёт файл, затем проявляет рабочий стол сверху вниз
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Window {
    id: win
    readonly property var args: Qt.application.arguments.slice(Qt.application.arguments.indexOf("--") + 1)
    readonly property string mode: args[0] || "shot"
    readonly property bool isNode: mode === "node"
    property bool go: mode !== "reveal"

    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput | Qt.WindowDoesNotAcceptFocus
    width: isNode ? 560 : Screen.width
    height: isNode ? 96 : Screen.height

    LS.Window.scope: "wired-events"
    LS.Window.layer: LS.Window.LayerOverlay
    LS.Window.anchors: isNode ? (LS.Window.AnchorTop | LS.Window.AnchorRight)
                              : (LS.Window.AnchorTop | LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight)
    LS.Window.margins.top: isNode ? 24 : 0
    LS.Window.margins.right: isNode ? 24 : 0
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone

    Timer { running: true; interval: win.isNode ? 3800 : (win.mode === "reveal" ? 15000 : 600); onTriggered: if (win.go) Qt.quit(); else win.go = true }

    // ── shot ──
    Item {
        anchors.fill: parent; visible: win.mode === "shot"
        Rectangle { id: flash; anchors.fill: parent; color: "#dce6ff"
            NumberAnimation on opacity { from: 0.35; to: 0; duration: 380; easing.type: Easing.OutExpo } }
        Repeater {
            model: 9
            Rectangle {
                x: (Math.random() - 0.5) * 60; width: win.width
                y: Math.random() * win.height; height: 4 + Math.random() * 40
                color: index % 3 === 0 ? "#e8607e" : "#6898f7"
                SequentialAnimation on opacity { PauseAnimation { duration: Math.random() * 150 }
                    NumberAnimation { from: 0.55; to: 0; duration: 260 } }
            }
        }
    }

    // ── node ──
    Rectangle {
        id: plate
        anchors.fill: parent; visible: win.isNode
        color: "#e60b1233"; border.color: "#6898f7"; border.width: 1
        property string full: "NEW NODE: " + (win.args[1] || "unknown")
        property int shown: 0
        Timer { running: win.isNode && plate.shown < plate.full.length; interval: 22; repeat: true; onTriggered: plate.shown++ }
        SequentialAnimation on opacity { running: win.isNode
            NumberAnimation { from: 0; to: 1; duration: 60 } NumberAnimation { to: 0.2; duration: 40 }
            NumberAnimation { to: 1; duration: 50 } PauseAnimation { duration: 3200 }
            NumberAnimation { to: 0; duration: 300 } }
        Text { x: 18; y: 12; color: "#5f78b8"; font.family: "FiraCode Nerd Font Mono"; font.pixelSize: 13
               text: "// PROTOCOL 7 · " + Qt.formatTime(new Date(), "hh:mm:ss") }
        Text { x: 18; y: 38; width: parent.width - 36; elide: Text.ElideRight
               color: "#dce6ff"; font.family: "FiraCode Nerd Font Mono"; font.pixelSize: 22
               text: plate.full.slice(0, plate.shown) + (plate.shown < plate.full.length ? "█" : "") }
        Rectangle { anchors.bottom: parent.bottom; height: 2; color: "#6898f7"
            NumberAnimation on width { running: win.isNode; from: 0; to: plate.width; duration: 3500 } }
    }

    // ── reveal ──
    Timer {   // ждём сигнала, что сплэш закрылся
        running: win.mode === "reveal" && !win.go; interval: 30; repeat: true
        onTriggered: { const x = new XMLHttpRequest(); x.open("GET", "file://" + win.args[1], false);
                       try { x.send(); if (x.responseText) win.go = true } catch (e) {} }   // файл непустой — пора
    }
    Item {
        id: reveal
        anchors.fill: parent; visible: win.mode === "reveal" && win.go
        readonly property int rows: 48
        readonly property int step: 22
        Repeater {
            model: reveal.rows
            Rectangle {
                width: win.width; y: index * win.height / reveal.rows; height: win.height / reveal.rows + 1
                color: "#050b24"
                SequentialAnimation on opacity { running: reveal.visible
                    PauseAnimation { duration: 120 + index * reveal.step + Math.random() * 40 }
                    NumberAnimation { to: 0; duration: 90 } }
            }
        }
        Rectangle {   // строчная развёртка
            width: win.width; height: 3; color: "#8eb4fb"; opacity: 0.8
            NumberAnimation on y { running: reveal.visible; from: 0; to: win.height; duration: 120 + reveal.rows * reveal.step }
        }
        Timer { running: reveal.visible; interval: 400 + reveal.rows * reveal.step; onTriggered: Qt.quit() }
    }
}
