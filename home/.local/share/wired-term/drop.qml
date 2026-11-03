// Выпадающий Wired Term: живёт в фоне скрытым, F12 (служба wired-term-drop-toggle) выдвигает его сверху экрана.
import QtQuick
import QtQuick.Window
import org.kde.layershell as LS

Term {
    drop: true
    visible: false
    width: Screen.width; height: Math.round(Screen.height * 0.5)
    LS.Window.scope: "wired-term-drop"
    LS.Window.layer: LS.Window.LayerTop
    LS.Window.anchors: LS.Window.AnchorTop | LS.Window.AnchorLeft | LS.Window.AnchorRight
    LS.Window.exclusionZone: -1
    LS.Window.keyboardInteractivity: LS.Window.KeyboardInteractivityOnDemand
}
