import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Centered floating power overlay matching LauncherMenu's style and position (Super+P).
// Actions: Shut Down, Reboot, Log Out. ←/→ (or ↑/↓) to pick, Enter/click to arm & confirm,
// Escape to disarm or close.
CenterOverlay {
    id: root

    readonly property var actions: [
        { id: "shutdown", label: "Shut Down", icon: "power" },
        { id: "reboot", label: "Reboot", icon: "reboot" },
        { id: "logout", label: "Log Out", icon: "logout" }
    ]
    property int selected: 0
    property string armedId: ""

    function disarm() {
        root.armedId = "";
        disarmTimer.stop();
    }

    function move(delta) {
        const n = root.actions.length;
        root.selected = (root.selected + delta + n) % n;
        root.disarm();
    }

    function activate(i) {
        const action = root.actions[i];
        if (!action)
            return;
        root.selected = i;
        if (root.armedId !== action.id) {
            root.armedId = action.id;
            disarmTimer.restart();
            return;
        }
        root.disarm();
        PowerService.run(action.id);
        root.close();
    }

    panelWidth: Math.round(460 * Theme.fontScale)
    centered: true                  // exact same position and dimmed backdrop as LauncherMenu
    dim: true
    customEscape: true

    onEscapeRequested: {
        if (root.armedId !== "")
            root.disarm();
        else
            root.close();
    }

    onIsOpenChanged: {
        if (root.isOpen) {
            root.selected = 0;
            root.disarm();
        } else {
            root.disarm();
        }
    }
    onVisibleChanged: {
        if (root.visible)
            Qt.callLater(() => { if (root && keyHost) keyHost.forceActiveFocus(); });
    }

    Timer {
        running: root.isOpen
        interval: 60
        onTriggered: keyHost.forceActiveFocus()
    }

    Timer {
        id: disarmTimer
        interval: 3000
        onTriggered: root.armedId = ""
    }

    ColumnLayout {
        id: keyHost
        Layout.fillWidth: true
        spacing: Theme.menuSpacing
        focus: true

        Keys.onLeftPressed: root.move(-1)
        Keys.onRightPressed: root.move(1)
        Keys.onUpPressed: root.move(-1)
        Keys.onDownPressed: root.move(1)
        Keys.onReturnPressed: root.activate(root.selected)
        Keys.onEnterPressed: root.activate(root.selected)
        Keys.onEscapePressed: {
            if (root.armedId !== "")
                root.disarm();
            else
                root.close();
        }

        // ── 1. Top Power Banner (Badge fill; urgent while armed) ─
        MenuBanner {
            icon: "power"
            title: "Power"
            subtitle: root.armedId !== "" ? "Press Enter or click again to confirm" : "←/→ select · Esc close"
            fill: root.armedId !== "" ? Theme.urgent : Theme.badgeFill
            fg: root.armedId !== "" ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
        }

        // ── 2. Session Action Tiles Card ────────────────────────
        MenuCard {
            spacing: Math.round(Theme.menuSpacing * 0.85)

            SectionHeader { text: "Session" }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.menuSpacing

                Repeater {
                    model: root.actions

                    delegate: Rectangle {
                        id: tile
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selected
                        readonly property bool armed: root.armedId === modelData.id

                        Layout.fillWidth: true
                        implicitHeight: Math.round(92 * Theme.fontScale)
                        radius: Theme.menuRadius
                        color: armed ? Theme.urgent
                             : tileMouse.pressed ? Theme.badgePressed
                             : isSelected ? Theme.surfaceHover : Theme.surface
                        border.width: isSelected && !armed ? Math.max(1, Theme.thinBorderWidth) : 0
                        border.color: Theme.accent
                        scale: tileMouse.pressed ? 0.96 : 1.0

                        Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: Math.round(Theme.menuSpacing * 0.6)

                            ThemedIcon {
                                Layout.alignment: Qt.AlignHCenter
                                name: tile.modelData.icon
                                size: Math.round(Theme.menuIconSize * 1.45)
                                color: tile.armed ? Theme.contrastOn(Theme.urgent)
                                     : tile.isSelected ? Theme.accent : Theme.text
                            }
                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: tile.armed ? "Confirm" : tile.modelData.label
                                font.weight: Font.Bold
                                color: tile.armed ? Theme.contrastOn(Theme.urgent) : Theme.text
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                if (root.selected !== tile.index) {
                                    root.selected = tile.index;
                                    root.disarm();
                                }
                            }
                            onClicked: root.activate(tile.index)
                        }
                    }
                }
            }

            StyledText {
                visible: !PowerService.live
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "Dry run — nothing is executed. Enable livePower in Settings → System"
                dim: true
                wrapMode: Text.WordWrap
                font.pixelSize: Theme.menuFontSizeSmall
            }
        }
    }
}
