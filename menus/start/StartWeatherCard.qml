import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Compact Weather Bento card for the Start Menu Dashboard.
// Clicking refreshes weather (or opens location hint if unconfigured); right-click toggles C/F.
MenuCard {
    id: root

    property bool active: true
    readonly property string tempText: WeatherService.ready
        ? (WeatherService.temp + "°" + WeatherService.unit)
        : (WeatherService.loading ? "…" : "—°")
    readonly property string subText: !WeatherService.configured ? "Set location"
        : WeatherService.loading ? "Updating…"
        : WeatherService.ready ? (WeatherService.label || WeatherService.locationName || "Clear")
        : (WeatherService.error || "Offline")

    pad: Math.round(Theme.menuPadding * 0.9)
    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(14 * Theme.fontScale)

        ThemedIcon {
            name: WeatherService.ready ? WeatherService.icon : "weather-sun"
            size: Math.round(46 * Theme.fontScale)
            color: WeatherService.ready ? Theme.accent : Theme.textDim
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Math.round(2 * Theme.fontScale)

            StyledText {
                text: root.tempText
                font.pixelSize: Math.round(26 * Theme.fontScale)
                font.weight: Font.Bold
                color: Theme.text
            }

            StyledText {
                Layout.fillWidth: true
                text: root.subText
                font.pixelSize: Theme.menuFontSizeSmall
                color: Theme.textDim
                elide: Text.ElideRight
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                ConfigService.set("weatherUnit", WeatherService.unit === "C" ? "F" : "C");
            } else if (WeatherService.configured) {
                WeatherService.refresh();
            }
        }
    }
}
