import QtQuick
import QtTest
TestCase {
    name: "wheel"; when: windowShown
    property var w
    function test_wheel() {
        const c = Qt.createComponent("file:///home/d3r/.local/share/d3r-files/Files.qml");
        verify(c.status === Component.Ready, c.errorString());
        w = c.createObject(null, { width: 1200, height: 700 });
        w.go("/usr/bin"); wait(800);
        const v = w.view();
        compare(v.contentY, 0);
        mouseWheel(v, 300, 200, 0, -120);   // вниз
        wait(100);
        verify(v.contentY > 0, "прокрутка вниз: contentY=" + v.contentY);
        const z = w.cfgZoom ? 0 : 0;
        mouseWheel(v, 300, 200, 0, -120); wait(50);
        const y2 = v.contentY;
        mouseWheel(v, 300, 200, 0, 120); wait(50);
        verify(v.contentY < y2, "прокрутка вверх");
        for (const [mode, x] of [["list", 40], ["grid", 60], ["grid", 400]]) {
            w.setView(mode); wait(300);
            const vv = w.view(); vv.contentY = 0;
            mouseWheel(vv, x, 100, 0, -120); wait(100);
            verify(vv.contentY > 0, mode + " x=" + x + ": contentY=" + vv.contentY);
        }
        w.setView("list"); wait(300);
        const r0 = w.rowH;
        mouseWheel(w.view(), 40, 100, 0, 120, Qt.NoButton, Qt.ControlModifier); wait(300);
        verify(w.rowH > r0, "Ctrl+колесо увеличивает: " + r0 + " → " + w.rowH);
        mouseWheel(w.view(), 40, 100, 0, -120, Qt.NoButton, Qt.ControlModifier); wait(300);
        compare(w.rowH, r0, "Ctrl+колесо назад");
        mousePress(v, 300, 200, Qt.BackButton); mouseRelease(v, 300, 200, Qt.BackButton); wait(300);
        compare(w.path, "/home/d3r", "боковая «назад» над списком");
        w.fwd(); wait(300);
        const pl = w.contentItem; mousePress(pl, 60, 300, Qt.BackButton); mouseRelease(pl, 60, 300, Qt.BackButton); wait(300);
        compare(w.path, "/home/d3r", "боковая «назад»");
        mousePress(v, 300, 200, Qt.ForwardButton); mouseRelease(v, 300, 200, Qt.ForwardButton); wait(300);
        compare(w.path, "/usr/bin", "боковая «вперёд»");
    }
}
