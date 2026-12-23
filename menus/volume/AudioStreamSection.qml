import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services"
import "../../components"

// Master Volume / Microphone slider with a clickable `>` / `v` dropdown arrow next to the title
// that expands per-instance (per-application) audio sliders and mute icon badges.
ColumnLayout {
    id: root

    property string label: "Volume"
    property string fallbackIcon: "speaker"
    property string fallbackMuteIcon: "speaker-mute"
    property real value: 100
    property var streams: []            // [{ id, name, icon, volume, muted }]
    property bool expanded: false

    signal toggleExpanded()
    signal moved(real value)
    signal streamVolumeMoved(string streamId, real volume01)
    signal streamMuteToggled(string streamId)

    Layout.fillWidth: true
    spacing: 5

    ListModel { id: streamModel }

    // Diff streams by id in-place so Repeater delegates (and active slider drags) are never destroyed on volume updates.
    function _syncStreams() {
        const list = root.expanded ? (root.streams ?? []) : [];
        const keep = Object.create(null);
        for (let i = 0; i < list.length; i++) keep[String(list[i]?.id ?? "")] = true;
        for (let i = streamModel.count - 1; i >= 0; i--)
            if (!keep[streamModel.get(i).sid]) streamModel.remove(i);
        for (let i = 0; i < list.length; i++) {
            const s = list[i], sid = String(s?.id ?? "");
            if (sid === "") continue;
            const nm = String(s?.name ?? ""), ic = String(s?.icon ?? "");
            const vol = Number(s?.volume ?? 1), mut = !!s?.muted;
            let found = -1;
            for (let j = i; j < streamModel.count; j++)
                if (streamModel.get(j).sid === sid) { found = j; break; }
            if (found < 0) {
                streamModel.insert(i, { sid: sid, name: nm, icon: ic, volume: vol, muted: mut });
            } else {
                if (found !== i) streamModel.move(found, i, 1);
                const cur = streamModel.get(i);
                if (cur.name !== nm) streamModel.setProperty(i, "name", nm);
                if (cur.icon !== ic) streamModel.setProperty(i, "icon", ic);
                if (Math.abs(cur.volume - vol) > 0.0005) streamModel.setProperty(i, "volume", vol);
                if (cur.muted !== mut) streamModel.setProperty(i, "muted", mut);
            }
        }
    }

    Component.onCompleted: _syncStreams()
    onStreamsChanged: _syncStreams()
    onExpandedChanged: _syncStreams()

    // ── Header: clickable "Volume >" / "Microphone >" + master % ─────────
    RowLayout {
        Layout.fillWidth: true; spacing: 6

        Item {
            implicitWidth: titleRow.implicitWidth
            implicitHeight: Math.max(titleRow.implicitHeight, Math.round(22 * Theme.fontScale))

            RowLayout {
                id: titleRow; anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(5 * Theme.fontScale)
                StyledText { text: root.label; color: hdrMouse.containsMouse ? Theme.accent : Theme.text }
                ThemedIcon {
                    name: "chevron-right"; size: Math.round(Theme.menuIconSize * 0.72)
                    color: root.expanded || hdrMouse.containsMouse ? Theme.accent : Theme.textDim
                    rotation: root.expanded ? 90 : 0
                    Behavior on rotation { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
                }
            }
            MouseArea {
                id: hdrMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleExpanded()
            }
        }

        Item { Layout.fillWidth: true }
        StyledText { dim: true; font.pixelSize: Theme.menuFontSizeSmall; text: Math.round(masterSlider.shownValue) + "%" }
    }

    // ── Master ("General Audio") Slider ──────────────────────────────────
    ThemedSlider {
        id: masterSlider; from: 0; to: 100; stepSize: 1; wheelEnabled: true
        value: root.value; onMoved: v => root.moved(v)
    }

    // ── Expandable Per-Instance Sliders ──────────────────────────────────
    ColumnLayout {
        visible: root.expanded; Layout.fillWidth: true
        Layout.topMargin: Math.round(4 * Theme.fontScale)
        spacing: Math.round(8 * Theme.fontScale)

        StyledText {
            visible: streamModel.count === 0; Layout.fillWidth: true; dim: true
            font.pixelSize: Theme.menuFontSizeSmall; text: "No active apps"
        }

        Repeater {
            model: streamModel

            delegate: ColumnLayout {
                id: row
                required property string sid
                required property string name
                required property string icon
                required property real volume
                required property bool muted
                readonly property string iconUrl: icon === "" ? ""
                    : (Quickshell.iconPath(icon, true) || Quickshell.iconPath(icon.toLowerCase(), true) || "")

                Layout.fillWidth: true; spacing: 2

                RowLayout {
                    Layout.fillWidth: true; spacing: Math.round(8 * Theme.fontScale)
                    Item { Layout.preferredWidth: Math.round(28 * Theme.fontScale) }
                    StyledText {
                        Layout.fillWidth: true; dim: true; elide: Text.ElideRight
                        text: row.name; font.pixelSize: Theme.menuFontSizeSmall
                    }
                    StyledText {
                        dim: true; font.pixelSize: Theme.menuFontSizeSmall
                        text: row.muted ? "MUTE" : Math.round(instSlider.shownValue) + "%"
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: Math.round(8 * Theme.fontScale)

                    Rectangle {
                        Layout.preferredWidth: Math.round(28 * Theme.fontScale)
                        Layout.preferredHeight: Layout.preferredWidth; radius: width / 2
                        color: row.muted ? Theme.badgeFill
                             : (muteMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.width: Theme.thinBorderWidth; border.color: Theme.border

                        Image {
                            id: appImg; anchors.centerIn: parent
                            width: Math.round(17 * Theme.fontScale); height: width
                            visible: !row.muted && status === Image.Ready
                            source: row.iconUrl; sourceSize: Qt.size(36, 36); asynchronous: true; smooth: true
                        }
                        ThemedIcon {
                            anchors.centerIn: parent; visible: row.muted || appImg.status !== Image.Ready
                            name: row.muted ? root.fallbackMuteIcon : root.fallbackIcon
                            size: Math.round(15 * Theme.fontScale)
                            color: row.muted ? Theme.textOnBadge : Theme.text
                        }
                        MouseArea {
                            id: muteMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: root.streamMuteToggled(row.sid)
                        }
                    }

                    ThemedSlider {
                        id: instSlider; Layout.fillWidth: true
                        from: 0; to: 100; stepSize: 1; wheelEnabled: true
                        opacity: row.muted ? 0.55 : 1.0
                        value: row.volume * 100
                        onMoved: v => root.streamVolumeMoved(row.sid, v / 100)
                    }
                }
            }
        }
    }
}
