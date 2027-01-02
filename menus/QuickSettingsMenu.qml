import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../components"
import "quick"
import "volume"

// Right attached Android 16 / M3 Expressive Quick Settings drawer (triggered by right status icons).
AttachedDrawer {
    id: root

    property string subview: (PopupService.quickSubview && PopupService.quickSubview !== "audio")
        ? PopupService.quickSubview : ""
    property bool audioExpanded: (subview === "") && PopupService.quickAudioOpen
    property int _slideDir: 0
    property bool _subviewMorph: false
    property bool _netHold: false
    property bool _btHold: false
    property bool _audioHold: false
    property bool _powerHold: false

    readonly property real maxAudioHeight: {
        const scrH = root.barWindow?.screen?.height ?? 1080;
        const avail = scrH - Theme.barHeight - DockService.reservedBottom - Math.round(440 * Theme.fontScale);
        return Math.max(Math.round(140 * Theme.fontScale), Math.min(Math.round(320 * Theme.fontScale), avail));
    }

    edge: "right"
    panelWidth: Math.round(372 * Theme.fontScale)
    showTopDivider: false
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
        const wantPower = open;
        if (wantPower !== root._powerHold) { root._powerHold = wantPower; PowerProfileService.setMenuOpen(wantPower); }
    }

    function openSubview(name) {
        const next = (name && name !== "audio") ? name : "";
        if (next === root.subview) return;
        root._slideDir = next !== "" ? 1 : -1;
        root._subviewMorph = true;
        subviewMorphTimer.restart();
        if (next !== "") {
            root.audioExpanded = false;
            PopupService.quickAudioOpen = false;
        }
        root.subview = next;
        PopupService.quickSubview = next;
    }

    function toggleAudioDropdown() {
        subviewMorphTimer.stop();
        root._subviewMorph = false;
        const next = !root.audioExpanded;
        root.audioExpanded = next;
        PopupService.quickAudioOpen = next;
    }

    function _playPageEnter() {
        pageEnterAnim.stop();
        if (!Theme.animEnabled || root._slideDir === 0) {
            pageLoader.slideX = 0;
            pageLoader.opacity = 1;
            return;
        }
        const dist = Math.round(28 * Theme.fontScale);
        pageLoader.slideX = root._slideDir * dist;
        pageLoader.opacity = 0;
        pageEnterAnim.restart();
    }

    Component.onCompleted: {
        if (root.isOpen) {
            BrightnessService.refresh();
            SystemInfoService.refresh();
            root._syncHolds();
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            root._slideDir = 0;
            root._subviewMorph = false;
            subviewMorphTimer.stop();
            const nextSub = (PopupService.quickSubview && PopupService.quickSubview !== "audio")
                ? PopupService.quickSubview : "";
            root.subview = nextSub;
            if (pageLoader.item && pageLoader.item.resetAnimReady)
                pageLoader.item.resetAnimReady();
            root.audioExpanded = (nextSub === "") && PopupService.quickAudioOpen;
            BrightnessService.refresh();
            SystemInfoService.refresh();
        } else {
            if (!PopupService.activeId.startsWith("quickSettings@")) {
                PopupService.quickAudioOpen = false;
                PopupService.quickSubview = "";
            }
        }
        root._syncHolds();
    }

    onClosed: {
        if (!root.isOpen) {
            root.audioExpanded = false;
            if (root.subview !== "") {
                root._slideDir = 0;
                root._subviewMorph = false;
                root.subview = "";
            }
            if (!PopupService.activeId.startsWith("quickSettings@")) {
                PopupService.quickSubview = "";
                PopupService.quickAudioOpen = false;
            }
            PopupService.scheduleGc();
        }
    }

    onSubviewChanged: root._syncHolds()

    Component.onDestruction: {
        root.subview = "";
        if (root._netHold) { root._netHold = false; NetworkService.setMenuOpen(false); }
        if (root._btHold) { root._btHold = false; BluetoothService.setMenuOpen(false); }
        if (root._audioHold) { root._audioHold = false; AudioService.setMenuOpen(false); }
        if (root._powerHold) { root._powerHold = false; PowerProfileService.setMenuOpen(false); }
    }

    Connections {
        target: PopupService
        function onQuickSubviewChanged() {
            if (!root.isOpen) return;
            const next = (PopupService.quickSubview && PopupService.quickSubview !== "audio")
                ? PopupService.quickSubview : "";
            if (next !== root.subview)
                root.openSubview(next);
        }
        function onQuickAudioOpenChanged() {
            if (!root.isOpen) return;
            root.audioExpanded = (root.subview === "") && PopupService.quickAudioOpen;
        }
    }

    Timer {
        id: shotTimer
        interval: 180
        onTriggered: Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/screenshot.sh"), "region"])
    }

    Timer {
        id: subviewMorphTimer
        interval: Theme.durNormal + 50
        onTriggered: root._subviewMorph = false
    }

    ParallelAnimation {
        id: pageEnterAnim
        NumberAnimation { target: pageLoader; property: "slideX"; to: 0; duration: Theme.durNormal; easing.type: Theme.easing }
        NumberAnimation { target: pageLoader; property: "opacity"; to: 1; duration: Theme.durNormal; easing.type: Theme.easing }
    }

    Item {
        id: pageViewport
        readonly property real targetH: pageLoader.item ? pageLoader.item.implicitHeight : 0
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        implicitHeight: targetH
        clip: true

        Behavior on implicitHeight {
            enabled: (root._subviewMorph || root.subview !== "") && Theme.animEnabled
            NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
        }

        Loader {
            id: pageLoader
            property real slideX: 0
            width: pageViewport.width
            active: root.isOpen || root.visible
            sourceComponent: root.subview === "wifi" ? wifiSub
                           : root.subview === "bluetooth" ? btSub
                           : root.subview === "clipboard" ? clipSub
                           : mainComp
            transform: Translate { x: pageLoader.slideX }
            onLoaded: root._playPageEnter()
        }
    }

    Component {
        id: mainComp
        ColumnLayout {
            id: mainView
            property bool outOpen: true
            property bool inOpen: false
            property string picker: ""
            property bool _ready: false
            readonly property string userName: {
                const raw = String(SystemInfoService.userHost || Quickshell.env("USER") || "user");
                const i = raw.indexOf("@");
                return i > 0 ? raw.slice(0, i) : raw;
            }

            function resetAnimReady() {
                mainView._ready = false;
                mainView.picker = "";
                if (audioDropLoader.item) audioDropLoader.item.resetScroll();
                Qt.callLater(() => { if (mainView) mainView._ready = true; });
            }

            Component.onCompleted: Qt.callLater(() => { if (mainView) mainView._ready = true; })
            spacing: Math.round(Theme.menuSpacing * 1.1)

            Connections {
                target: root
                function onAudioExpandedChanged() {
                    if (!root.audioExpanded) pickerResetTimer.restart();
                    else pickerResetTimer.stop();
                }
            }

            Timer {
                id: pickerResetTimer
                interval: Theme.durNormal + 20
                onTriggered: {
                    if (!root.audioExpanded) {
                        mainView.picker = "";
                        if (audioDropLoader.item) audioDropLoader.item.resetScroll();
                    }
                }
            }

            // ── Header: user badge + uptime + circular actions ─────────
            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(9 * Theme.fontScale)

                Rectangle {
                    implicitWidth: Math.round(34 * Theme.fontScale)
                    implicitHeight: implicitWidth
                    radius: implicitHeight / 2
                    color: Theme.cardBg

                    ThemedIcon {
                        anchors.centerIn: parent
                        name: "arch"
                        size: Math.round(17 * Theme.fontScale)
                        color: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    StyledText {
                        Layout.fillWidth: true
                        text: mainView.userName
                        font.pixelSize: Theme.menuFontSize
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    StyledText {
                        Layout.fillWidth: true
                        visible: SystemInfoService.uptime !== ""
                        text: "up " + SystemInfoService.uptime
                        font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                        dim: true
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitHeight: Math.round(32 * Theme.fontScale)
                    implicitWidth: layLbl.implicitWidth + Math.round(20 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: layArea.containsMouse ? Theme.surfaceHover : Theme.surface

                    Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

                    StyledText {
                        id: layLbl
                        anchors.centerIn: parent
                        text: LayoutService.currentLabel || "ENG"
                        font.pixelSize: Theme.menuFontSizeSmall
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        id: layArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: LayoutService.next()
                    }
                }

                CircleIconButton {
                    icon: "dashboard"
                    size: Math.round(32 * Theme.fontScale)
                    onClicked: PopupService.openStartTab("home", root.screenName)
                }
                CircleIconButton {
                    icon: "settings"
                    size: Math.round(32 * Theme.fontScale)
                    onClicked: PopupService.open(PopupService.makeId("settings", root.screenName))
                }
                CircleIconButton {
                    icon: "power"
                    size: Math.round(32 * Theme.fontScale)
                    onClicked: PopupService.open(PopupService.makeId("powerOverlay", root.screenName))
                }
            }

            // ── Android 16 shape-morphing 2-column quick toggle grid ───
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

            // ── Chunky M3 Expressive Sliders Card (laptop backlights + volume) ──
            MenuCard {
                pad: Math.round(Theme.menuPadding * 0.85)
                spacing: Math.round(9 * Theme.fontScale)

                ThemedSlider {
                    visible: BrightnessService.available
                    Layout.fillWidth: true
                    barMode: true
                    icon: "brightness"
                    from: 1; to: 100; stepSize: 1; wheelEnabled: true
                    value: Math.round(BrightnessService.brightness * 100)
                    valueText: Math.round(BrightnessService.brightness * 100) + "%"
                    onMoved: v => BrightnessService.setBrightness(v / 100)
                }

                ThemedSlider {
                    visible: BrightnessService.kbdAvailable
                    Layout.fillWidth: true
                    barMode: true
                    icon: "kbd-brightness"
                    from: 0; to: Math.max(1, BrightnessService.kbdMax); stepSize: 1; wheelEnabled: true
                    value: Math.round(BrightnessService.kbdBrightness * Math.max(1, BrightnessService.kbdMax))
                    valueText: BrightnessService.kbdBrightness <= 0.001 ? "Off" : Math.round(BrightnessService.kbdBrightness * 100) + "%"
                    onMoved: v => BrightnessService.setKbdBrightness(v / Math.max(1, BrightnessService.kbdMax))
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * Theme.fontScale)

                        ThemedSlider {
                            Layout.fillWidth: true
                            barMode: true
                            icon: AudioService.muted ? "speaker-mute" : (AudioService.volume < 0.34 ? "speaker-low" : "speaker")
                            iconColor: AudioService.muted ? Theme.urgent : Theme.accent
                            iconClickable: true
                            fillColor: AudioService.muted ? Theme.textFaint : Theme.badgeFill
                            from: 0; to: 100; stepSize: 1; wheelEnabled: true
                            value: Math.round(AudioService.volume * 100)
                            valueText: AudioService.muted ? "Mute" : (Math.round(AudioService.volume * 100) + "%")
                            onIconClicked: AudioService.toggleMute()
                            onMoved: v => AudioService.setVolume(v / 100)
                        }

                        CircleIconButton {
                            icon: "chevron-right"
                            size: Math.round(38 * Theme.fontScale)
                            active: root.audioExpanded
                            rotation: root.audioExpanded ? 90 : 0
                            Behavior on rotation {
                                enabled: Theme.animEnabled
                                NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing }
                            }
                            onClicked: root.toggleAudioDropdown()
                        }
                    }

                    // Inline expandable Audio Control dropdown directly under the volume slider
                    Item {
                        id: audioDrop
                        readonly property real topGap: Math.round(10 * Theme.fontScale)
                        readonly property real innerGap: Math.round(8 * Theme.fontScale)
                        readonly property real flickH: Math.min(audioDropLoader.item ? audioDropLoader.item.contentH : 0, root.maxAudioHeight)
                        readonly property real targetH: topGap + 1 + innerGap + flickH

                        Layout.fillWidth: true
                        Layout.preferredHeight: implicitHeight
                        implicitHeight: root.audioExpanded ? targetH : 0
                        clip: true
                        opacity: root.audioExpanded ? 1.0 : 0.0
                        enabled: root.audioExpanded

                        Behavior on implicitHeight {
                            enabled: mainView._ready && Theme.animEnabled
                            NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                        }
                        Behavior on opacity {
                            enabled: mainView._ready && Theme.animEnabled
                            NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                        }

                        Loader {
                            id: audioDropLoader
                            width: audioDrop.width
                            active: root.audioExpanded || audioDrop.implicitHeight > 1
                            sourceComponent: Component {
                                Item {
                                    id: audioSlideWrap
                                    readonly property real contentH: audioContent.implicitHeight
                                    function resetScroll() { audioFlick.contentY = 0; }
                                    width: audioDrop.width
                                    height: audioDrop.targetH
                                    y: root.audioExpanded ? 0 : -Math.round(10 * Theme.fontScale)

                                    Behavior on y {
                                        enabled: mainView._ready && Theme.animEnabled
                                        NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing }
                                    }

                                    Rectangle {
                                        id: audioDivider
                                        anchors.top: parent.top
                                        anchors.topMargin: audioDrop.topGap
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 1
                                        color: Qt.alpha(Theme.text, 0.10)
                                    }

                                    Flickable {
                                        id: audioFlick
                                        anchors.top: audioDivider.bottom
                                        anchors.topMargin: audioDrop.innerGap
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: audioDrop.flickH
                                        contentWidth: width
                                        contentHeight: audioContent.implicitHeight
                                        interactive: contentHeight > height
                                        clip: true
                                        boundsBehavior: Flickable.StopAtBounds

                                        ColumnLayout {
                                            id: audioContent
                                            width: audioFlick.width
                                            spacing: Math.round(8 * Theme.fontScale)

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: Math.round(6 * Theme.fontScale)
                                                StyledText {
                                                    Layout.fillWidth: true
                                                    text: "Sound Output & Input"
                                                    dim: true
                                                    font.pixelSize: Theme.menuFontSizeSmall
                                                    font.weight: Font.DemiBold
                                                }
                                                StyledText {
                                                    text: AudioService.backendLabel
                                                    dim: true
                                                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                                }
                                            }

                                            AudioDeviceHeader {
                                                icon: AudioService.muted ? "speaker-mute"
                                                    : (AudioService.volume < 0.34 ? "speaker-low" : "speaker")
                                                title: "Output"
                                                device: AudioService.deviceName
                                                devices: AudioService.outputs
                                                selectable: AudioService.live && AudioService.backend !== "none"
                                                expanded: mainView.picker === "output"
                                                onToggleExpanded: mainView.picker = mainView.picker === "output" ? "" : "output"
                                                onDevicePicked: id => { AudioService.setDefaultOutput(id); mainView.picker = ""; }
                                            }

                                            AudioStreamSection {
                                                enabled: !AudioService.live || AudioService.backend !== "none"
                                                label: "Volume"
                                                fallbackIcon: "speaker"
                                                fallbackMuteIcon: "speaker-mute"
                                                value: AudioService.volume * 100
                                                streams: AudioService.outputStreams
                                                expanded: mainView.outOpen
                                                onToggleExpanded: mainView.outOpen = !mainView.outOpen
                                                onMoved: v => AudioService.setVolume(v / 100)
                                                onStreamVolumeMoved: (id, v01) => AudioService.setOutputStreamVolume(id, v01)
                                                onStreamMuteToggled: id => AudioService.toggleOutputStreamMute(id)
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 1
                                                color: Qt.alpha(Theme.text, 0.10)
                                            }

                                            AudioDeviceHeader {
                                                icon: AudioService.inputMuted ? "mic-mute" : "mic"
                                                title: "Input"
                                                device: AudioService.inputName
                                                devices: AudioService.inputs
                                                selectable: AudioService.live && AudioService.backend !== "none"
                                                expanded: mainView.picker === "input"
                                                onToggleExpanded: mainView.picker = mainView.picker === "input" ? "" : "input"
                                                onDevicePicked: id => { AudioService.setDefaultInput(id); mainView.picker = ""; }
                                            }

                                            AudioStreamSection {
                                                enabled: AudioService.inputAvailable
                                                label: "Mic"
                                                fallbackIcon: "mic"
                                                fallbackMuteIcon: "mic-mute"
                                                value: AudioService.inputVolume * 100
                                                streams: AudioService.inputStreams
                                                expanded: mainView.inOpen
                                                onToggleExpanded: mainView.inOpen = !mainView.inOpen
                                                onMoved: v => AudioService.setInputVolume(v / 100)
                                                onStreamVolumeMoved: (id, v01) => AudioService.setInputStreamVolume(id, v01)
                                                onStreamMuteToggled: id => AudioService.toggleInputStreamMute(id)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Bottom status pills (Battery on laptops, USB when connected) ──
            RowLayout {
                visible: BatteryService.available || UsbService.hasUsb
                Layout.fillWidth: true
                spacing: Math.round(6 * Theme.fontScale)

                Rectangle {
                    visible: BatteryService.available
                    implicitHeight: Math.round(30 * Theme.fontScale)
                    implicitWidth: batRow.implicitWidth + Math.round(16 * Theme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: Theme.cardBg

                    RowLayout {
                        id: batRow
                        anchors.centerIn: parent
                        spacing: Math.round(5 * Theme.fontScale)

                        ThemedIcon {
                            name: BatteryService.icon
                            size: Math.round(14 * Theme.fontScale)
                            color: BatteryService.low ? Theme.urgent
                                 : BatteryService.charging ? Theme.badgeFill : Theme.accent
                        }
                        StyledText {
                            text: Math.round(BatteryService.percent) + "%"
                            font.pixelSize: Theme.menuFontSizeSmall
                            font.weight: Font.Bold
                        }
                        StyledText {
                            visible: BatteryService.timeText !== ""
                            text: "· " + BatteryService.timeText
                            font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                            dim: true
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                CircleIconButton {
                    visible: UsbService.hasUsb
                    icon: "usb"
                    size: Math.round(30 * Theme.fontScale)
                    onClicked: { UsbService.openFileManager(""); root.close(); }
                }
            }
        }
    }

    Component { id: wifiSub; QuickWifiSubview { active: root.isOpen || root.visible; onBack: root.openSubview("") } }
    Component { id: btSub;   QuickBluetoothSubview { active: root.isOpen || root.visible; onBack: root.openSubview("") } }
    Component { id: clipSub; QuickClipboardSubview { active: root.isOpen || root.visible; onBack: root.openSubview(""); onDone: root.close() } }
}
