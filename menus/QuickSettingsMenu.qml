import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../components"
import "quick"

// Right attached Windows-11-style Quick Settings drawer (triggered by clicking right status icons).
AttachedDrawer {
    id: root

    property string subview: PopupService.quickSubview || ""
    property bool _netHold: false
    property bool _btHold: false
    property bool _audioHold: false

    edge: "right"
    panelWidth: Math.round(365 * Theme.fontScale)
    showTopDivider: true
    bodyPad: Math.round(Theme.menuPadding * 0.9)

    function _syncHolds() {
        const open = root.isOpen;
        const wantNet = open && root.subview === "wifi";
        if (wantNet !== root._netHold) {
            root._netHold = wantNet;
            NetworkService.setMenuOpen(wantNet);
            if (wantNet && NetworkService.wifiEnabled && !NetworkService.scanning) NetworkService.scan();
        }
        const wantBt = open && root.subview === "bluetooth";
        if (wantBt !== root._btHold) { root._btHold = wantBt; BluetoothService.setMenuOpen(wantBt); }
        const wantAudio = open;
        if (wantAudio !== root._audioHold) { root._audioHold = wantAudio; AudioService.setMenuOpen(wantAudio); }
    }

    function openSubview(name) {
        root.subview = name;
        PopupService.quickSubview = name;
    }

    onIsOpenChanged: {
        if (isOpen) {
            root.subview = PopupService.quickSubview || "";
            BrightnessService.refresh();
        }
        root._syncHolds();
    }
    onSubviewChanged: root._syncHolds()
    Component.onDestruction: { root.subview = ""; root._syncHolds(); }

    Timer {
        id: shotTimer
        interval: 180
        onTriggered: Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/screenshot.sh"), "region"])
    }

    Loader {
        Layout.fillWidth: true
        active: root.isOpen || root.visible
        sourceComponent: root.subview === "wifi" ? wifiSub
                       : root.subview === "bluetooth" ? btSub
                       : root.subview === "audio" ? audioSub
                       : root.subview === "clipboard" ? clipSub
                       : mainComp
    }

    Component {
        id: mainComp
        ColumnLayout {
            spacing: Theme.menuSpacing

            // 2×3 quick toggle grid
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Math.round(8 * Theme.fontScale)
                rowSpacing: Math.round(8 * Theme.fontScale)

                QuickToggleTile {
                    icon: NetworkService.wiredConnected ? "ethernet" : (NetworkService.wifiEnabled ? "wifi" : "wifi-off")
                    title: "Wi-Fi"
                    subtitle: NetworkService.wiredConnected ? "Ethernet"
                            : !NetworkService.wifiEnabled ? "Off"
                            : NetworkService.connected ? NetworkService.ssid : "On"
                    active: NetworkService.wifiEnabled || NetworkService.wiredConnected
                    hasChevron: true
                    onToggled: NetworkService.toggleWifi()
                    onMoreClicked: root.openSubview("wifi")
                }

                QuickToggleTile {
                    icon: BluetoothService.enabled ? "bluetooth" : "bluetooth-off"
                    title: "Bluetooth"
                    subtitle: BluetoothService.blocked ? "Blocked"
                            : !BluetoothService.available ? "Unavailable"
                            : !BluetoothService.enabled ? "Off"
                            : BluetoothService.connected ? BluetoothService.connectedName : "On"
                    active: BluetoothService.enabled
                    hasChevron: true
                    tileEnabled: BluetoothService.available || BluetoothService.blocked
                    onToggled: BluetoothService.toggle()
                    onMoreClicked: root.openSubview("bluetooth")
                }

                QuickToggleTile {
                    icon: "dnd"
                    title: "Do Not Disturb"
                    subtitle: NotificationService.dnd ? "On" : "Off"
                    active: NotificationService.dnd
                    onToggled: NotificationService.dnd = !NotificationService.dnd
                }

                QuickToggleTile {
                    icon: PowerProfileService.available ? "bolt" : "paintbrush"
                    title: PowerProfileService.available ? "Power Mode" : "Animations"
                    subtitle: PowerProfileService.available
                        ? (PowerProfileService.shortLabels[PowerProfileService.profile] ?? PowerProfileService.profile)
                        : (ConfigService.options.animationsEnabled ? "On" : "Off")
                    active: PowerProfileService.available
                        ? PowerProfileService.profile === "performance"
                        : ConfigService.options.animationsEnabled
                    onToggled: {
                        if (PowerProfileService.available) PowerProfileService.cycle();
                        else ConfigService.set("animationsEnabled", !ConfigService.options.animationsEnabled);
                    }
                }

                QuickToggleTile {
                    icon: "clipboard"
                    title: "Clipboard"
                    subtitle: ClipboardService.count > 0 ? (ClipboardService.count + " items") : "Empty"
                    active: ClipboardService.count > 0
                    hasChevron: true
                    onToggled: root.openSubview("clipboard")
                    onMoreClicked: root.openSubview("clipboard")
                }

                QuickToggleTile {
                    icon: "camera"
                    title: "Screenshot"
                    subtitle: "Region"
                    active: false
                    onToggled: { root.close(); shotTimer.restart(); }
                }
            }

            // Brightness + Volume sliders card
            MenuCard {
                pad: Math.round(Theme.menuPadding * 0.85)
                spacing: Math.round(10 * Theme.fontScale)

                RowLayout {
                    visible: BrightnessService.available
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theme.fontScale)
                    ThemedIcon { name: "brightness"; size: Theme.menuIconSize; color: Theme.accent }
                    ThemedSlider {
                        Layout.fillWidth: true
                        from: 1; to: 100; stepSize: 1; wheelEnabled: true
                        value: Math.round(BrightnessService.brightness * 100)
                        onMoved: v => BrightnessService.setBrightness(v / 100)
                    }
                    StyledText {
                        Layout.preferredWidth: Math.round(34 * Theme.fontScale)
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.menuFontSizeSmall
                        text: Math.round(BrightnessService.brightness * 100) + "%"
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * Theme.fontScale)
                    ThemedIcon {
                        name: AudioService.muted ? "speaker-mute" : (AudioService.volume < 0.34 ? "speaker-low" : "speaker")
                        size: Theme.menuIconSize
                        color: AudioService.muted ? Theme.urgent : Theme.accent
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AudioService.toggleMute() }
                    }
                    ThemedSlider {
                        Layout.fillWidth: true
                        from: 0; to: 100; stepSize: 1; wheelEnabled: true
                        value: Math.round(AudioService.volume * 100)
                        onMoved: v => AudioService.setVolume(v / 100)
                    }
                    StyledText {
                        Layout.preferredWidth: Math.round(34 * Theme.fontScale)
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.menuFontSizeSmall
                        text: AudioService.muted ? "Mute" : (Math.round(AudioService.volume * 100) + "%")
                    }
                    CircleIconButton {
                        icon: "chevron-right"
                        size: Math.round(24 * Theme.fontScale)
                        onClicked: root.openSubview("audio")
                    }
                }
            }

            // Footer strip: Battery / Layout / USB + quick navigation icons
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(6 * Theme.fontScale)

                Rectangle {
                    visible: BatteryService.available
                    implicitHeight: Math.round(28 * Theme.fontScale)
                    implicitWidth: batRow.implicitWidth + Math.round(14 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: Theme.surface
                    RowLayout {
                        id: batRow; anchors.centerIn: parent; spacing: Math.round(4 * Theme.fontScale)
                        ThemedIcon { name: BatteryService.icon; size: Math.round(14 * Theme.fontScale); color: BatteryService.low ? Theme.urgent : Theme.accent }
                        StyledText { text: Math.round(BatteryService.percent) + "%"; font.pixelSize: Theme.menuFontSizeSmall }
                    }
                }

                Rectangle {
                    implicitHeight: Math.round(28 * Theme.fontScale)
                    implicitWidth: layLbl.implicitWidth + Math.round(14 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: layArea.containsMouse ? Theme.surfaceHover : Theme.surface
                    StyledText {
                        id: layLbl; anchors.centerIn: parent
                        text: LayoutService.currentLabel || "ENG"
                        font.pixelSize: Theme.menuFontSizeSmall
                    }
                    MouseArea { id: layArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: LayoutService.next() }
                }

                CircleIconButton {
                    visible: UsbService.hasUsb
                    icon: "usb"
                    size: Math.round(28 * Theme.fontScale)
                    onClicked: { UsbService.openFileManager(""); root.close(); }
                }

                Item { Layout.fillWidth: true }

                CircleIconButton { icon: "dashboard"; size: Math.round(28 * Theme.fontScale); onClicked: PopupService.openStartTab("home", root.screenName) }
                CircleIconButton { icon: "settings"; size: Math.round(28 * Theme.fontScale); onClicked: PopupService.open(PopupService.makeId("settings", root.screenName)) }
                CircleIconButton { icon: "power"; size: Math.round(28 * Theme.fontScale); onClicked: PopupService.open(PopupService.makeId("powerOverlay", root.screenName)) }
            }
        }
    }

    Component { id: wifiSub;  QuickWifiSubview { active: root.isOpen || root.visible; onBack: root.openSubview("") } }
    Component { id: btSub;    QuickBluetoothSubview { active: root.isOpen || root.visible; onBack: root.openSubview("") } }
    Component { id: audioSub; QuickAudioSubview { onBack: root.openSubview("") } }
    Component { id: clipSub;  QuickClipboardSubview { onBack: root.openSubview(""); onDone: root.close() } }
}
