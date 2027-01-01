import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Windows-style right status icons cluster (USB, Clipboard, Bluetooth, Network, Volume, Battery).
// Clicking drops down the Quick Settings drawer; scrolling adjusts volume with OSD.
Rectangle {
    id: root

    property string screenName: ""
    readonly property string menuId: PopupService.makeId("quickSettings", root.screenName)
    readonly property bool active: PopupService.isOpen(root.menuId)
    readonly property bool hovered: area.containsMouse
    readonly property string netIcon: NetworkService.wiredConnected ? "ethernet"
        : NetworkService.wifiEnabled && NetworkService.connected
          ? (NetworkService.strength >= 50 ? "wifi" : "wifi-low") : "wifi-off"
    readonly property string volIcon: AudioService.muted ? "speaker-mute"
        : AudioService.volume < 0.34 ? "speaker-low" : "speaker"
    readonly property string btIcon: BluetoothService.enabled ? "bluetooth" : "bluetooth-off"
    readonly property bool showNotifDot: NotificationService.dnd || NotificationService.history.length > 0

    property real _wheelAcc: 0

    implicitWidth: row.implicitWidth + (Theme.floatingBar ? Math.round(18 * Theme.scale) : Math.round(10 * Theme.scale))
    implicitHeight: Theme.floatingBar ? Theme.barHeight : Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent"
         : (root.active ? Qt.alpha(Theme.text, 0.16)
          : area.containsMouse ? Qt.alpha(Theme.text, 0.12)
          : "transparent")
    border.width: 0

    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Math.round(7 * Theme.scale)

        ThemedIcon {
            visible: UsbService.hasUsb
            name: "usb"
            size: Math.round(Theme.iconSize * 0.88)
            color: Theme.accent
        }
        ThemedIcon {
            visible: ClipboardService.available
            name: "clipboard"
            size: Math.round(Theme.iconSize * 0.88)
            color: root.active ? Theme.accent : Theme.text
        }
        ThemedIcon {
            visible: BluetoothService.available || BluetoothService.daemonInstalled
            name: root.btIcon
            size: Math.round(Theme.iconSize * 0.88)
            color: BluetoothService.connected ? Theme.accent
                 : BluetoothService.enabled ? Theme.text : Theme.textDim
        }
        ThemedIcon {
            name: root.netIcon
            size: Math.round(Theme.iconSize * 0.88)
            color: (NetworkService.wiredConnected || NetworkService.connected)
                ? (root.active ? Theme.accent : Theme.text) : Theme.textDim
        }
        ThemedIcon {
            name: root.volIcon
            size: Math.round(Theme.iconSize * 0.88)
            color: AudioService.muted ? Theme.urgent : (root.active ? Theme.accent : Theme.text)
        }
        RowLayout {
            visible: BatteryService.available
            spacing: Math.round(3 * Theme.scale)

            ThemedIcon {
                name: BatteryService.icon
                size: Math.round(Theme.iconSize * 0.92)
                color: BatteryService.low && !BatteryService.charging ? Theme.urgent
                     : BatteryService.charging ? Theme.badgeFill : Theme.text
            }
            StyledText {
                text: Math.round(BatteryService.percent) + "%"
                font.pixelSize: Math.max(9, Math.round(Theme.fontSize * 0.88))
                font.weight: Font.Bold
                color: BatteryService.low && !BatteryService.charging ? Theme.urgent
                     : BatteryService.charging ? Theme.badgeFill : Theme.text
            }
        }
        Rectangle {
            visible: root.showNotifDot
            width: 5
            height: 5
            radius: 2.5
            color: NotificationService.dnd ? Theme.urgent : Theme.badgeFill
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (!root.active) {
                PopupService.quickSubview = "";
                PopupService.quickAudioOpen = false;
            }
            PopupService.toggle(root.menuId);
        }
        onWheel: event => {
            root._wheelAcc += event.angleDelta.y;
            const steps = Math.trunc(root._wheelAcc / 120);
            if (steps === 0) return;
            root._wheelAcc -= steps * 120;
            AudioService.changeVolume(steps * 0.05);
            OsdService.show("volume", root.screenName);
        }
    }
}
