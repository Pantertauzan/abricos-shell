import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Horizontal pinned-programs strip inside StartAppsPage with slot numbers (1..9), reorder, and unpin buttons.
MenuCard {
    id: root

    RowLayout {
        Layout.fillWidth: true

        StyledText {
            text: "Pinned (" + DockService.entries.length + ")"
            font.weight: Font.Bold
            font.pixelSize: Theme.menuFontSizeSmall
            Layout.fillWidth: true
        }

        Rectangle {
            visible: DockService.hasApps
            implicitWidth: clrTxt.implicitWidth + Math.round(14 * Theme.fontScale)
            implicitHeight: Math.round(22 * Theme.fontScale)
            radius: Math.max(6, Theme.badgeRadius - 3)
            color: clrArea.containsMouse ? Theme.urgent : Theme.surface

            StyledText {
                id: clrTxt
                anchors.centerIn: parent
                text: "Clear"
                font.pixelSize: Theme.menuFontSizeSmall
                color: clrArea.containsMouse ? Theme.contrastOn(Theme.urgent) : Theme.textDim
            }
            MouseArea {
                id: clrArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DockService.clearApps()
            }
        }
    }

    StyledText {
        visible: !DockService.hasApps
        Layout.fillWidth: true
        dim: true
        wrapMode: Text.WordWrap
        font.pixelSize: Theme.menuFontSizeSmall
        text: "No apps pinned yet. Select programs below to pin them to the top bar (Super+1..9 to open/focus, Super+Shift+1..9 for a new window)."
    }

    ListView {
        id: pinnedList
        visible: DockService.hasApps
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(52 * Theme.fontScale)
        orientation: ListView.Horizontal
        spacing: Math.round(6 * Theme.fontScale)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: DockService.entries

        function runKeepScroll(fn) {
            const savedX = pinnedList.contentX;
            fn();
            Qt.callLater(() => {
                if (!pinnedList) return;
                const maxX = Math.max(0, pinnedList.contentWidth - pinnedList.width);
                pinnedList.contentX = Math.max(0, Math.min(savedX, maxX));
            });
        }

        WheelHandler {
            target: null
            onWheel: event => {
                const maxX = Math.max(0, pinnedList.contentWidth - pinnedList.width);
                if (maxX <= 0) return;
                const delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                if (delta === 0) return;
                pinnedList.contentX = Math.max(0, Math.min(maxX, pinnedList.contentX - delta * 0.5));
                event.accepted = true;
            }
        }

        delegate: Rectangle {
            id: chip
            required property var modelData
            required property int index
            readonly property string ico: AppService.iconSource(modelData)

            height: Math.round(48 * Theme.fontScale)
            width: chipRow.implicitWidth + Math.round(12 * Theme.fontScale)
            radius: Math.max(8, Theme.badgeRadius)
            color: Theme.surface
            border.width: Math.max(1, Theme.thinBorderWidth)
            border.color: Theme.cardBorder

            RowLayout {
                id: chipRow
                anchors.centerIn: parent
                spacing: Math.round(4 * Theme.fontScale)

                StyledText {
                    visible: chip.index < 9
                    text: String(chip.index + 1)
                    color: Theme.textFaint
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 2)
                    font.weight: Font.DemiBold
                    Layout.alignment: Qt.AlignVCenter
                }

                Item {
                    id: chipIconBox
                    implicitWidth: Math.round(24 * Theme.fontScale)
                    implicitHeight: implicitWidth

                    Image {
                        id: chipImg
                        anchors.fill: parent
                        visible: chip.ico !== "" && status === Image.Ready
                        source: chip.ico
                        sourceSize: Qt.size(chipIconBox.implicitWidth * 2, chipIconBox.implicitHeight * 2)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        smooth: true
                    }
                    ThemedIcon {
                        anchors.centerIn: parent
                        visible: !chipImg.visible
                        name: "apps"
                        size: Math.round(18 * Theme.fontScale)
                        color: Theme.textDim
                    }
                }

                Rectangle {
                    visible: chip.index > 0
                    implicitWidth: Math.round(20 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.max(4, Theme.badgeRadius - 4)
                    color: lArea.containsMouse ? Theme.surfaceHover : "transparent"
                    ThemedIcon { anchors.centerIn: parent; name: "chevron-left"; size: Math.round(12 * Theme.fontScale); color: Theme.textDim }
                    MouseArea { id: lArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pinnedList.runKeepScroll(() => DockService.moveEntry(chip.modelData, -1)) }
                }

                Rectangle {
                    visible: chip.index < DockService.entries.length - 1
                    implicitWidth: Math.round(20 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.max(4, Theme.badgeRadius - 4)
                    color: rArea.containsMouse ? Theme.surfaceHover : "transparent"
                    ThemedIcon { anchors.centerIn: parent; name: "chevron-right"; size: Math.round(12 * Theme.fontScale); color: Theme.textDim }
                    MouseArea { id: rArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pinnedList.runKeepScroll(() => DockService.moveEntry(chip.modelData, 1)) }
                }

                Rectangle {
                    implicitWidth: Math.round(20 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.max(4, Theme.badgeRadius - 4)
                    color: xArea.containsMouse ? Theme.urgent : "transparent"
                    ThemedIcon { anchors.centerIn: parent; name: "close"; size: Math.round(11 * Theme.fontScale); color: xArea.containsMouse ? Theme.contrastOn(Theme.urgent) : Theme.textDim }
                    MouseArea { id: xArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pinnedList.runKeepScroll(() => DockService.removeEntry(chip.modelData)) }
                }
            }
        }
    }
}
