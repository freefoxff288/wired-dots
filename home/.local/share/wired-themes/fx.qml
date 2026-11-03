// Переход между темами Wired: слой над рабочим столом, но под окнами. Пока под ним меняется тема и
// перезапускается Plasma, здесь развёртка сверху вниз открывает новые обои; файл-звонок «done» — плавно растаять.
// fx.qml -- <старые обои> <новые обои> <цвет акцента> <файл-звонок>
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Window {
    id: win
    readonly property var args: { const a = Qt.application.arguments; return a.slice(a.indexOf("--") + 1); }
    width: Screen.width; height: Screen.height
    visible: true
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
    LS.Window.scope: "wired-theme-fx"
    LS.Window.layer: LS.Window.LayerBottom
    LS.Window.anchors: LS.Window.AnchorTop | LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone

    property real p: 0          // 0..1 — докуда дошла развёртка
    Item {
        id: stage
        anchors.fill: parent
        Image {   // старые обои — ровно то, что сейчас на рабочем столе
            anchors.fill: parent; source: win.args[0]; fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(win.width, win.height); asynchronous: false
        }
        Item {   // новые обои под «шторкой», которая опускается вместе с развёрткой
            width: parent.width; height: parent.height * win.p; clip: true
            Image {
                width: stage.width; height: stage.height; source: win.args[1]; fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(win.width, win.height); asynchronous: false
            }
        }
        Rectangle {   // свечение над линией развёртки
            width: parent.width; height: 140; y: parent.height * win.p - height
            opacity: win.p > 0 && win.p < 1 ? 1 : 0
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: Qt.alpha(win.args[2], 0.28) }
            }
        }
        Rectangle {   // сама линия
            width: parent.width; height: 2; y: parent.height * win.p - 1
            color: Qt.lighter(win.args[2], 1.4); opacity: win.p > 0 && win.p < 1 ? 0.9 : 0
        }
        Canvas {   // строки развёртки, как у обоев Wired Live
            anchors.fill: parent
            onPaint: { const g = getContext("2d"); g.fillStyle = Qt.rgba(0, 0, 0, 0.06); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
        }
    }

    SequentialAnimation {
        running: true
        PauseAnimation { duration: 80 }
        NumberAnimation { target: win; property: "p"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutCubic }
    }
    NumberAnimation { id: fadeOut; target: stage; property: "opacity"; to: 0; duration: 650; easing.type: Easing.InOutQuad
                      onFinished: Qt.quit() }

    // полоска поверх панели (слой Top): на время перезапуска Plasma панель плавно гаснет, а не мигает
    property bool panelHidden: false
    Window {
        width: Screen.width; height: 60
        visible: true; color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
        LS.Window.scope: "wired-theme-fx-panel"
        LS.Window.layer: LS.Window.LayerTop
        LS.Window.anchors: LS.Window.AnchorBottom | LS.Window.AnchorLeft | LS.Window.AnchorRight
        LS.Window.exclusionZone: -1
        LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityNone
        Item {
            anchors.fill: parent; clip: true
            opacity: win.panelHidden && stage.opacity > 0 ? stage.opacity : 0
            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.InOutQuad } }
            Image {   // низ новых обоев — ровно то, что под панелью
                width: Screen.width; height: Screen.height; y: -(Screen.height - 60)
                source: win.args[1]; fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(Screen.width, Screen.height)
            }
        }
    }

    Timer {   // ждём «done» от apply.py (Plasma перезапустилась и нарисовала стол)
        interval: 100; running: true; repeat: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE) return;
                const v = (x.responseText || "").trim();
                if (v === "panel") win.panelHidden = true;
                if (v === "done" && win.p >= 1 && !fadeOut.running) fadeOut.start();
            };
            x.open("GET", "file://" + win.args[3]); x.send();
        }
    }
    Timer { interval: 12000; running: true; onTriggered: fadeOut.start() }   // страховка: никогда не висеть дольше
}
