// − значение +
import QtQuick
Row {
    id: stp
    property int value; property int from: 0; property int to: 100; property int step: 1; property string suffix: ""
    signal moved(int v)
    spacing: 6
    HeadBtn { glyph: "−"; width: 22; height: 20; onClicked: stp.moved(Math.max(stp.from, stp.value - stp.step)) }
    Label { width: 52; height: 20; horizontalAlignment: Text.AlignHCenter; color: Theme.light; text: stp.value + stp.suffix }
    HeadBtn { glyph: "+"; width: 22; height: 20; onClicked: stp.moved(Math.min(stp.to, stp.value + stp.step)) }
}
