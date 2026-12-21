import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Inline Wi-Fi connection & "Add new network" prompt shared by NetworkMenu and StartNetworkPage.
// Auto-focuses the SSID input when adding a new network, or the password input when prompted
// after clicking a secured network. Supports hidden networks, show/hide password, Enter & Esc.
Rectangle {
    id: root

    property bool showPass: false
    property bool hiddenNet: false

    function _syncFromService() {
        if (!NetworkService.promptOpen) return;
        root.showPass = false;
        root.hiddenNet = false;
        ssidInput.text = NetworkService.promptSsid;
        passInput.text = "";
        Qt.callLater(() => {
            if (!NetworkService.promptOpen) return;
            if (NetworkService.promptNew || ssidInput.text.trim() === "")
                ssidInput.forceActiveFocus();
            else
                passInput.forceActiveFocus();
        });
    }

    function submit() {
        if (NetworkService.busy) return;
        NetworkService.connectWithPassword(ssidInput.text, passInput.text, root.hiddenNet);
    }

    visible: NetworkService.promptOpen
    Layout.fillWidth: true
    implicitHeight: col.implicitHeight + pad * 2
    readonly property real pad: Math.round(Theme.menuPadding * 0.8)
    radius: Theme.badgeRadius; color: Theme.surface
    border.width: Theme.thinBorderWidth; border.color: Theme.badgeFill

    Connections {
        target: NetworkService
        function onPromptOpenChanged() { root._syncFromService(); }
        function onPromptSsidChanged() { if (NetworkService.promptOpen) root._syncFromService(); }
    }
    Component.onCompleted: root._syncFromService()

    ColumnLayout {
        id: col
        anchors.fill: parent; anchors.margins: root.pad
        spacing: Math.round(Theme.menuSpacing * 0.7)

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            ThemedIcon { name: NetworkService.promptNew ? "wifi" : "lock"; size: Theme.menuIconSize; color: Theme.badgeFill }
            StyledText {
                Layout.fillWidth: true; font.weight: Font.Bold; elide: Text.ElideRight
                text: NetworkService.promptNew ? "Add new network" : ("Connect · " + NetworkService.promptSsid)
            }
            CircleIconButton { icon: "close"; enabled: !NetworkService.busy; onClicked: NetworkService.closePrompt() }
        }

        // Editable SSID box (shown when adding a new/hidden network).
        Rectangle {
            visible: NetworkService.promptNew
            Layout.fillWidth: true; implicitHeight: Math.round(30 * Theme.fontScale)
            radius: Theme.badgeRadius; color: Theme.cardBg
            border.width: 1; border.color: ssidInput.activeFocus ? Theme.badgeFill : Theme.border

            TextInput {
                id: ssidInput
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.menuPadding * 0.7)
                anchors.rightMargin: Math.round(Theme.menuPadding * 0.7)
                verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                color: Theme.text; selectionColor: Theme.badgeFill; selectedTextColor: Theme.badgeFg
                font.family: Theme.fontFamily; font.pixelSize: Theme.menuFontSize; font.weight: Theme.fontWeight
                onAccepted: passInput.forceActiveFocus()
                Keys.onEscapePressed: event => { event.accepted = true; NetworkService.closePrompt(); }
            }
            StyledText { anchors.fill: ssidInput; visible: ssidInput.text === ""; text: "Network name (SSID)"; color: Theme.textFaint }
        }

        // Password box with Show / Hide toggle.
        Rectangle {
            Layout.fillWidth: true; implicitHeight: Math.round(30 * Theme.fontScale)
            radius: Theme.badgeRadius; color: Theme.cardBg
            border.width: 1; border.color: passInput.activeFocus ? Theme.badgeFill : Theme.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.menuPadding * 0.7)
                anchors.rightMargin: Math.round(Theme.menuPadding * 0.45)
                spacing: 6

                Item {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    TextInput {
                        id: passInput
                        anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true
                        echoMode: root.showPass ? TextInput.Normal : TextInput.Password
                        color: Theme.text; selectionColor: Theme.badgeFill; selectedTextColor: Theme.badgeFg
                        font.family: Theme.fontFamily; font.pixelSize: Theme.menuFontSize; font.weight: Theme.fontWeight
                        onAccepted: root.submit()
                        Keys.onEscapePressed: event => { event.accepted = true; NetworkService.closePrompt(); }
                    }
                    StyledText {
                        anchors.fill: passInput; visible: passInput.text === ""; color: Theme.textFaint
                        text: NetworkService.promptNew ? "Password (optional for open)" : "Wi-Fi password"
                    }
                }

                Rectangle {
                    implicitWidth: showLbl.implicitWidth + Math.round(12 * Theme.fontScale)
                    implicitHeight: Math.round(22 * Theme.fontScale)
                    radius: Theme.badgeRadius; color: showMouse.containsMouse ? Theme.surfaceHover : Theme.surface

                    StyledText {
                        id: showLbl; anchors.centerIn: parent
                        text: root.showPass ? "Hide" : "Show"
                        dim: !showMouse.containsMouse; font.pixelSize: Theme.menuFontSizeSmall
                    }
                    MouseArea {
                        id: showMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.showPass = !root.showPass
                    }
                }
            }
        }

        SwitchRow {
            visible: NetworkService.promptNew; Layout.fillWidth: true
            label: "Hidden network"; checked: root.hiddenNet; enabled: !NetworkService.busy
            onToggled: c => root.hiddenNet = c
        }

        StyledText {
            visible: NetworkService.lastError !== ""; Layout.fillWidth: true
            text: NetworkService.lastError; color: Theme.urgent
            wrapMode: Text.WordWrap; font.pixelSize: Theme.menuFontSizeSmall
        }

        RowLayout {
            Layout.fillWidth: true; spacing: Math.round(Theme.menuSpacing * 0.6)
            MenuButton { Layout.fillWidth: true; text: "Cancel"; enabled: !NetworkService.busy; onClicked: NetworkService.closePrompt() }
            MenuButton {
                Layout.fillWidth: true; icon: "check"; highlighted: true
                text: NetworkService.busy ? "Connecting…" : "Connect"
                enabled: !NetworkService.busy && ssidInput.text.trim() !== ""
                onClicked: root.submit()
            }
        }
    }
}
