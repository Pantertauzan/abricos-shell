import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Bento Grid Dashboard inside Start Menu:
//   Top:    [Time/Date + Weather | System Info]
//   Main:   [Calendar | Compact Media over SystemMonitorGauges]
//   Bottom: Auto-focused StartSearchBar for instant app search & launch
ColumnLayout {
    id: root

    property bool active: true
    property string screenName: ""
    signal openTab(string tabId)
    signal launchDone()

    function focusSearch() {
        searchBar.focusInput();
    }

    spacing: Theme.menuSpacing

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(124 * Theme.fontScale)
        spacing: Theme.menuSpacing

        StartWeatherCard {
            active: root.active
            Layout.fillWidth: true
            Layout.preferredWidth: 46
            Layout.fillHeight: true
        }

        StartSysInfoCard {
            Layout.fillWidth: true
            Layout.preferredWidth: 54
            Layout.fillHeight: true
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Theme.menuSpacing

        StartCalendarCard {
            active: root.active
            Layout.fillWidth: true
            Layout.preferredWidth: 36
            Layout.fillHeight: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 64
            Layout.fillHeight: true
            spacing: Theme.menuSpacing

            StartMediaCard {
                active: root.active
                Layout.fillWidth: true
            }

            MenuCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                pad: Math.round(Theme.menuPadding * 0.65)

                SystemMonitorGauges {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    active: root.active
                    compact: true
                }
            }
        }
    }

    StartSearchBar {
        id: searchBar
        active: root.active
        onLaunchDone: root.launchDone()
    }
}
