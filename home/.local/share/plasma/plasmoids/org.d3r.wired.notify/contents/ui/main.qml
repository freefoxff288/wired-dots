// Центр уведомлений Wired на панели. Сервер и всплывашки — Plasma (её же модель истории), здесь — история в стиле
// Wired, действия, «не беспокоить». Значок на панели статичен: анимация только при новом уведомлении (GPU не греем).
import QtQuick
import QtQuick.Layouts
import QtCore
import org.kde.plasma.plasmoid
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NM

PlasmoidItem {
    id: root
    readonly property string mono: "FiraCode Nerd Font Mono"

    // ── палитра текущей темы Wired (~/.config/wired-theme.json, её пишет apply.py) ──
    property var th: ({ bg: "#050b24", panel: "#0a1233", head: "#0e1640", btn: "#16215a", text: "#dce6ff",
                        dim: "#5f78b8", acc: "#6898f7", light: "#8eb4fb", sel: "#3056e0" })
    Timer {
        interval: 2000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: {
            const x = new XMLHttpRequest();
            x.onreadystatechange = () => {
                if (x.readyState !== XMLHttpRequest.DONE || !x.responseText) return;
                try { const t = JSON.parse(x.responseText); if (t.acc && t.acc !== root.th.acc) root.th = t; } catch (e) {}
            };
            x.open("GET", StandardPaths.writableLocation(StandardPaths.HomeLocation) + "/.config/wired-theme.json"); x.send();
        }
    }

    NM.Settings { id: nset; live: true }
    property date now: new Date()
    readonly property bool dnd: nset.notificationsInhibitedUntil > now
    function setDnd(ms) {   // 0 — выключить; иначе на ms миллисекунд
        now = new Date();
        nset.notificationsInhibitedUntil = ms ? new Date(now.getTime() + ms) : new Date(0);
        nset.save();
    }
    function untilMorning() { const d = new Date(); d.setDate(d.getDate() + (d.getHours() >= 8 ? 1 : 0)); d.setHours(8, 0, 0, 0); return d - new Date(); }

    NM.Notifications {
        id: hist
        showExpired: true; showDismissed: true; showJobs: false
        showNotifications: true
        sortMode: NM.Notifications.SortByDate
        groupMode: NM.Notifications.GroupDisabled
        onUnreadNotificationsCountChanged: if (unreadNotificationsCount > 0 && !root.expanded) ping.restart()
    }
    readonly property int unread: hist.unreadNotificationsCount
    onExpandedChanged: { if (root.expanded) { now = new Date(); hist.lastRead = new Date(); } }
    Timer { interval: 30000; running: root.expanded || root.dnd; repeat: true; onTriggered: root.now = new Date() }

    function ago(d) {
        const s = Math.max(0, (now - d) / 1000);
        if (s < 60) return "now";
        if (s < 3600) return Math.floor(s / 60) + " мин";
        if (d.toDateString() === now.toDateString()) return Qt.formatTime(d, "hh:mm");
        return Qt.formatDateTime(d, "dd.MM hh:mm");
    }

    toolTipMainText: "Уведомления"
    toolTipSubText: (unread ? unread + " новых" : "нет новых") + (dnd ? " · не беспокоить до " + Qt.formatDateTime(nset.notificationsInhibitedUntil, "dd.MM hh:mm") : "")

    // ══════ на панели: значок + счётчик ══════
    compactRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2
        Layout.minimumWidth: Layout.preferredWidth
        Kirigami.Icon {
            id: bell
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.smallMedium; height: width
            source: root.dnd ? "notifications-disabled" : "notifications"
            opacity: root.dnd ? 0.5 : (ma.containsMouse ? 1 : 0.85)
            scale: ma.containsMouse ? 1.12 : 1
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            transformOrigin: Item.Top
        }
        SequentialAnimation {   // новое уведомление: колокольчик качнулся один раз
            id: ping
            NumberAnimation { target: bell; property: "rotation"; to: 16; duration: 90 }
            NumberAnimation { target: bell; property: "rotation"; to: -12; duration: 140 }
            NumberAnimation { target: bell; property: "rotation"; to: 6; duration: 120 }
            NumberAnimation { target: bell; property: "rotation"; to: 0; duration: 160; easing.type: Easing.OutCubic }
        }
        Rectangle {
            visible: root.unread > 0
            anchors.right: parent.right; anchors.top: parent.top; anchors.topMargin: 2
            width: Math.max(height, cnt.implicitWidth + 6); height: 14; radius: 7
            color: root.th.acc; border.width: 1; border.color: root.th.bg
            Text { id: cnt; anchors.centerIn: parent; font.family: root.mono; font.pixelSize: 9; font.bold: true
                   color: root.th.bg; text: root.unread > 99 ? "99+" : root.unread }
        }
        MouseArea {
            id: ma
            anchors.fill: parent; hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onClicked: m => { if (m.button === Qt.MiddleButton) root.setDnd(root.dnd ? 0 : 3600000); else root.expanded = !root.expanded; }
        }
    }

    // ══════ всплывающее окно: история ══════
    fullRepresentation: Rectangle {
        id: pop
        Layout.preferredWidth: 460; Layout.preferredHeight: 560
        Layout.minimumWidth: 380; Layout.minimumHeight: 300
        color: root.th.bg; radius: 8; clip: true

        Canvas {   // строки развёртки, как в остальных Wired-окнах
            anchors.fill: parent; z: 5
            onPaint: { const g = getContext("2d"); g.reset(); g.fillStyle = Qt.rgba(0, 0, 0, 0.14); for (let y = 0; y < height; y += 3) g.fillRect(0, y, width, 1); }
        }

        // заголовок
        Text {
            x: 16; y: 14
            font.family: root.mono; font.pixelSize: 13; textFormat: Text.StyledText; color: root.th.dim
            text: "<b><font color='" + root.th.acc + "'>NOTIFY</font></b> // " + (hist.count ? hist.count + " in log" : "silence")
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 12; y: 10; spacing: 6; z: 6
            Btn { label: root.dnd ? "◌ dnd до " + Qt.formatDateTime(nset.notificationsInhibitedUntil, "hh:mm") : "◉ online"; on: root.dnd
                  onClicked: root.dnd ? root.setDnd(0) : dndMenu.visible = !dndMenu.visible }
            Btn { label: "clear"; visible: hist.count > 0; onClicked: hist.clear(NM.Notifications.ClearExpired) }
        }
        Rectangle { x: 14; y: 40; width: parent.width - 28; height: 1; color: Qt.alpha(root.th.acc, 0.35) }

        // меню «не беспокоить»
        Column {
            id: dndMenu
            visible: false; z: 7
            anchors.right: parent.right; anchors.rightMargin: 12; y: 42; spacing: 4
            Repeater {
                model: [["на 1 час", 3600000], ["на 4 часа", 4 * 3600000], ["до утра", -1]]
                Btn { required property var modelData; width: 120; label: modelData[0]
                      onClicked: { root.setDnd(modelData[1] < 0 ? root.untilMorning() : modelData[1]); dndMenu.visible = false; } }
            }
        }

        Text {
            anchors.centerIn: parent; visible: hist.count === 0
            horizontalAlignment: Text.AlignHCenter
            font.family: root.mono; font.pixelSize: 13; color: root.th.dim
            text: "no messages from the wired_\n\n" + (root.dnd ? "◌ не беспокоить" : "")
        }

        ListView {
            id: list
            x: 10; y: 50; width: parent.width - 20; height: parent.height - 60
            clip: true; spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: hist
            add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220 }
                              NumberAnimation { property: "x"; from: 30; to: 0; duration: 260; easing.type: Easing.OutCubic } }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 160 } }
            displaced: Transition { NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic } }

            delegate: Rectangle {
                id: card
                required property int index
                required property var model
                readonly property bool fresh: model.created > hist.lastRead || !model.read
                readonly property bool critical: model.urgency === NM.Notifications.CriticalUrgency
                width: list.width; height: col.implicitHeight + 20
                radius: 7
                color: cm.containsMouse ? Qt.alpha(root.th.head, 0.95) : Qt.alpha(root.th.panel, 0.9)
                border.width: 1
                border.color: Qt.alpha(critical ? "#e8607e" : root.th.acc, cm.containsMouse ? 0.6 : 0.22)
                Behavior on color { ColorAnimation { duration: 150 } }
                Rectangle {   // полоса слева: новые и важные заметнее
                    x: 0; y: 8; width: 3; height: parent.height - 16; radius: 1.5
                    color: card.critical ? "#e8607e" : root.th.acc; opacity: card.fresh ? 1 : 0.3
                }
                MouseArea {
                    id: cm
                    anchors.fill: parent; hoverEnabled: true
                    cursorShape: card.model.hasDefaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (card.model.hasDefaultAction) { hist.invokeDefaultAction(hist.index(card.index, 0), NM.Notifications.Close); root.expanded = false; }
                }
                Kirigami.Icon {
                    x: 14; y: 12; width: 32; height: 32
                    source: card.model.iconName || card.model.applicationIconName || "dialog-information"
                }
                Column {
                    id: col
                    x: 56; y: 10; width: parent.width - 56 - 34; spacing: 3
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        font.family: root.mono; font.pixelSize: 11; color: root.th.dim
                        text: (card.model.applicationName || "system").toLowerCase() + " · " + root.ago(card.model.updated || card.model.created)
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight; visible: text !== ""
                        font.family: root.mono; font.pixelSize: 14; font.bold: true
                        color: card.fresh ? root.th.light : root.th.text
                        text: card.model.summary || ""; textFormat: Text.PlainText
                    }
                    Text {
                        width: parent.width; visible: text !== ""
                        wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
                        font.family: root.mono; font.pixelSize: 12; color: root.th.text; opacity: 0.85
                        text: card.model.body || ""; textFormat: Text.StyledText
                        linkColor: root.th.light
                        onLinkActivated: l => Qt.openUrlExternally(l)
                    }
                    Flow {   // кнопки действий из уведомления
                        width: parent.width; spacing: 5; topPadding: 3
                        visible: (card.model.actionNames || []).length > 0
                        Repeater {
                            model: card.model.actionNames || []
                            Btn { required property int index; required property string modelData
                                  label: (card.model.actionLabels || [])[index] || modelData
                                  onClicked: hist.invokeAction(hist.index(card.index, 0), modelData, NM.Notifications.Close) }
                        }
                    }
                }
                Text {   // убрать из истории
                    anchors.right: parent.right; anchors.rightMargin: 10; y: 8
                    font.family: root.mono; font.pixelSize: 15; text: "×"
                    color: xm.containsMouse ? root.th.light : root.th.dim
                    opacity: cm.containsMouse || xm.containsMouse ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    MouseArea { id: xm; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true
                                onClicked: hist.close(hist.index(card.index, 0)) }
                }
            }
        }
    }

    component Btn: Rectangle {
        id: b
        property string label
        property bool on: false
        signal clicked
        width: Math.max(implicitWidth, bt.implicitWidth + 18); implicitWidth: bt.implicitWidth + 18; height: 22; radius: 4
        color: on ? Qt.alpha(root.th.sel, 0.6) : bm.containsMouse ? Qt.alpha(root.th.btn, 0.95) : Qt.alpha(root.th.head, 0.9)
        border.width: 1; border.color: Qt.alpha(root.th.acc, bm.containsMouse || on ? 0.7 : 0.3)
        Text { id: bt; anchors.centerIn: parent; font.family: root.mono; font.pixelSize: 11; color: b.on ? root.th.light : root.th.text; text: b.label }
        MouseArea { id: bm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: b.clicked() }
    }
}
