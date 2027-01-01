import QtQuick
import "../services"
import "../components"

// Single-line capsule clock & date readout on the right side of the top bar; clicking toggles the Calendar drawer.
Rectangle {
    id: root

    property string screenName: ""
    readonly property string menuId: PopupService.makeId("calendar", root.screenName)
    readonly property bool active: PopupService.isOpen(root.menuId)
    readonly property bool hovered: area.containsMouse
    readonly property string formatted: TimeService.format(ConfigService.options.clockFormat || "HH:mm dd/MM/yyyy")
    readonly property var parsed: parseClock(formatted)

    // Slightly larger bold time digits (inspired by StartClockCard), clamped cleanly inside Theme.badgeHeight.
    readonly property int timePixelSize: Math.min(Math.round(Theme.badgeHeight * 0.72), Math.max(11, Math.round(Theme.fontSize * 1.18)))
    readonly property int datePixelSize: Math.min(Math.round(Theme.badgeHeight * 0.62), Math.max(10, Math.round(Theme.fontSize * 0.92)))
    readonly property int colonDotSize: Math.max(2, Math.round(2.8 * Theme.scale))
    readonly property int sepDotSize: Math.max(3, Math.round(3.5 * Theme.scale))

    function cleanPart(s) {
        return String(s ?? "").replace(/^[\s·•|,-]+|[\s·•|,-]+$/g, "").trim();
    }

    function parseClock(raw) {
        const src = String(raw ?? "").trim();
        const re = /(^|[^0-9:])(\d{1,2}):(\d{2})(?::(\d{2}))?(?:\s*([AaPp][Mm])\b)?(?![0-9:])/;
        const m = re.exec(src);
        if (!m) {
            return {
                hasTime: false,
                hours: "", minutes: "", seconds: "", meridiem: "",
                before: "", after: "",
                fallback: src
            };
        }
        const timeStart = m.index + m[1].length;
        const timeEnd = m.index + m[0].length;
        return {
            hasTime: true,
            hours: m[2],
            minutes: m[3],
            seconds: m[4] || "",
            meridiem: m[5] || "",
            before: cleanPart(src.slice(0, timeStart)),
            after: cleanPart(src.slice(timeEnd)),
            fallback: src
        };
    }

    implicitWidth: contentRow.implicitWidth + (Theme.floatingBar ? Math.round(18 * Theme.scale) : Math.round(14 * Theme.scale))
    implicitHeight: Theme.floatingBar ? Theme.barHeight : Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent"
         : (root.active ? Theme.compositeOver(Theme.barPillBg, Qt.alpha(Theme.text, 0.14))
          : area.containsMouse ? Theme.barPillHoverBg
          : Theme.barPillBg)
    border.width: Theme.floatingBar ? 0 : 1
    border.color: Theme.border

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        height: root.implicitHeight
        spacing: Math.round(6 * Theme.scale)

        // Optional leading date/day segment (e.g. "ddd HH:mm")
        StyledText {
            visible: root.parsed.hasTime && root.parsed.before !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.parsed.before
            font.pixelSize: root.datePixelSize
            font.weight: Font.DemiBold
            color: Theme.textDim
        }

        Rectangle {
            visible: root.parsed.hasTime && root.parsed.before !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: root.sepDotSize
            height: width
            radius: width / 2
            color: Qt.alpha(Theme.accent, 0.72)
        }

        // Bold time digits with accent double-dot colon (inspired by StartClockCard)
        Row {
            visible: root.parsed.hasTime
            anchors.verticalCenter: parent.verticalCenter
            height: root.implicitHeight
            spacing: Math.max(2, Math.round(2.5 * Theme.scale))

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.parsed.hours
                font.pixelSize: root.timePixelSize
                font.weight: Font.Bold
                color: Theme.text
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(2, Math.round(3 * Theme.scale))

                Rectangle {
                    width: root.colonDotSize
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
                Rectangle {
                    width: root.colonDotSize
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.parsed.minutes
                font.pixelSize: root.timePixelSize
                font.weight: Font.Bold
                color: Theme.text
            }

            Column {
                visible: root.parsed.seconds !== ""
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.max(2, Math.round(3 * Theme.scale))

                Rectangle {
                    width: root.colonDotSize
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
                Rectangle {
                    width: root.colonDotSize
                    height: width
                    radius: width / 2
                    color: Theme.accent
                }
            }

            StyledText {
                visible: root.parsed.seconds !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: root.parsed.seconds
                font.pixelSize: root.timePixelSize
                font.weight: Font.Bold
                color: Theme.text
            }

            StyledText {
                visible: root.parsed.meridiem !== ""
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: Math.max(1, Math.round(2 * Theme.scale))
                text: root.parsed.meridiem
                font.pixelSize: root.datePixelSize
                font.weight: Font.Bold
                color: Theme.accent
            }
        }

        // Optional trailing date segment (e.g. "HH:mm dd/MM/yyyy")
        Rectangle {
            visible: root.parsed.hasTime && root.parsed.after !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: root.sepDotSize
            height: width
            radius: width / 2
            color: Qt.alpha(Theme.accent, 0.72)
        }

        StyledText {
            visible: root.parsed.hasTime && root.parsed.after !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.parsed.after
            font.pixelSize: root.datePixelSize
            font.weight: Font.DemiBold
            color: Theme.textDim
        }

        // Fallback for custom formats without an HH:mm time token
        StyledText {
            visible: !root.parsed.hasTime
            anchors.verticalCenter: parent.verticalCenter
            text: root.parsed.fallback
            font.pixelSize: root.timePixelSize
            font.weight: Font.Bold
            color: Theme.text
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: PopupService.toggle(root.menuId)
    }
}
