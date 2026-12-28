import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Combined Time/Date + Weather Bento card for the Start Menu Dashboard.
// Left-click refreshes weather; right-click toggles C/F.
MenuCard {
    id: root

    property bool active: true
    readonly property bool _use12h: /ap|AP/.test(String(ConfigService.options.clockFormat ?? "").replace(/'[^']*'/g, ""))
    readonly property string timeText: TimeService.format(root._use12h ? "h:mm AP" : "HH:mm")
    readonly property string dateText: TimeService.formatDate(TimeService.now, "ddd, d MMM")
    readonly property string tempText: WeatherService.ready
        ? (WeatherService.temp + "°" + WeatherService.unit)
        : (WeatherService.loading ? "…" : "—°")
    readonly property string subText: !WeatherService.configured ? "Set location"
        : WeatherService.loading ? "Updating…"
        : WeatherService.ready ? (WeatherService.label || WeatherService.locationName || "Clear")
        : (WeatherService.error || "Offline")

    pad: Math.round(Theme.menuPadding * 0.8)
    spacing: 0

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Math.round(12 * Theme.fontScale)

        // Left half: Time & Date
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(2 * Theme.fontScale)

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.timeText
                font.pixelSize: Math.round((root._use12h ? 22 : 26) * Theme.fontScale)
                font.weight: Font.Bold
                color: Theme.text
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.dateText
                font.pixelSize: Theme.menuFontSizeSmall
                color: Theme.textDim
                elide: Text.ElideRight
            }
        }

        // 1px vertical hairline divider
        Rectangle {
            width: 1
            Layout.fillHeight: true
            Layout.topMargin: Math.round(10 * Theme.fontScale)
            Layout.bottomMargin: Math.round(10 * Theme.fontScale)
            color: Theme.border
        }

        // Right half: Weather
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(10 * Theme.fontScale)

            ThemedIcon {
                name: WeatherService.ready ? WeatherService.icon : "weather-sun"
                size: Math.round(34 * Theme.fontScale)
                color: WeatherService.ready ? Theme.accent : Theme.textDim
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Math.round(1 * Theme.fontScale)

                StyledText {
                    text: root.tempText
                    font.pixelSize: Math.round(22 * Theme.fontScale)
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
