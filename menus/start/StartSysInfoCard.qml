import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../services"
import "../../components"

// System Info Bento card for Start Menu Dashboard: circular avatar + icon-prefixed OS, WM, and Uptime.
MenuCard {
    id: root

    component InfoLine: RowLayout {
        property string iconName: ""
        property string textVal: ""
        Layout.fillWidth: true
        spacing: Math.round(7 * Theme.fontScale)

        ThemedIcon {
            name: iconName
            size: Math.round(14 * Theme.fontScale)
            color: Theme.accent
        }
        StyledText {
            Layout.fillWidth: true
            text: textVal
            font.pixelSize: Theme.menuFontSizeSmall
            color: Theme.text
            elide: Text.ElideRight
        }
    }

    pad: Math.round(Theme.menuPadding * 0.85)
    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(14 * Theme.fontScale)

        ClippingRectangle {
            id: avatar
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(64 * Theme.fontScale)
            implicitHeight: implicitWidth
            radius: Math.round(implicitWidth / 2)
            color: Theme.surface

            Image {
                id: avatarImg
                anchors.fill: parent
                source: "file://" + encodeURI(Quickshell.shellPath("assets/mascot-cupcake.png")).replace(/#/g, "%23").replace(/\?/g, "%3F")
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
                cache: false
                scale: avatarArea.containsMouse ? 1.08 : 1.0
                Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }
            }

            MouseArea {
                id: avatarArea
                anchors.fill: parent
                hoverEnabled: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(5 * Theme.fontScale)

            InfoLine { iconName: "arch"; textVal: SystemInfoService.os || "Linux" }
            InfoLine { iconName: "monitor"; textVal: SystemInfoService.wm || "MangoWM" }
            InfoLine { iconName: "calendar"; textVal: SystemInfoService.uptime ? ("up " + SystemInfoService.uptime) : (SystemInfoService.userHost || "Abricos") }
        }
    }
}
