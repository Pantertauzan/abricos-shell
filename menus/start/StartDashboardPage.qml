import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Image-4-inspired Bento Grid Dashboard inside Start Menu:
//   Left/Center (70%): [Weather | System Info] over [Vertical Clock | Calendar | Vertical CPU/RAM/GPU]
//   Right (30%):       Tall Media player card with circular progress ring & Cava bars
//   Bottom:            Auto-focused StartSearchBar for instant app search & launch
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
        Layout.fillHeight: true
        spacing: Theme.menuSpacing

        // Left + Center Bento stack
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 7
            spacing: Theme.menuSpacing

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(148 * Theme.fontScale)
                spacing: Theme.menuSpacing

                StartWeatherCard {
                    active: root.active
                    Layout.fillWidth: true
                    Layout.preferredWidth: 4
                    Layout.fillHeight: true
                }

                StartSysInfoCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 6
                    Layout.fillHeight: true
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.menuSpacing

                StartClockCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 22
                    Layout.fillHeight: true
                }

                StartCalendarCard {
                    active: root.active
                    Layout.fillWidth: true
                    Layout.preferredWidth: 56
                    Layout.fillHeight: true
                }

                StartVStatsCard {
                    active: root.active
                    Layout.fillWidth: true
                    Layout.preferredWidth: 22
                    Layout.fillHeight: true
                }
            }
        }

        // Right Tall Media card
        StartMediaCard {
            active: root.active
            Layout.fillWidth: true
            Layout.preferredWidth: 3
            Layout.fillHeight: true
        }
    }

    StartSearchBar {
        id: searchBar
        active: root.active
        onLaunchDone: root.launchDone()
    }
}
