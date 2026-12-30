import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// System diagnostics & customizable keybinds tab inside BarSettingsMenu.
ColumnLayout {
    id: root

    property bool confirmReset: false
    property string editingId: ""
    property bool _superDown: false
    property bool _comboUsed: false
    spacing: Theme.joinedGap

    function _stopEditing() {
        root.editingId = "";
        root._superDown = false;
        root._comboUsed = false;
        KeybindService.capturing = false;
    }

    function _startEditing(id) {
        if (root.editingId === id) {
            root._stopEditing();
            return;
        }
        root.editingId = id;
        root._superDown = false;
        root._comboUsed = false;
        KeybindService.capturing = true;
    }

    onVisibleChanged: {
        if (!visible) {
            confirmReset = false;
            resetTimer.stop();
            root._stopEditing();
        }
    }
    Component.onDestruction: {
        if (KeybindService.capturing)
            KeybindService.capturing = false;
    }

    Timer { id: resetTimer; interval: 3000; onTriggered: root.confirmReset = false }

    // ── 1. Detected Daemons ─────────────────────────────────────
    MenuCard {
        groupPos: "top"
        RowLayout {
            Layout.fillWidth: true
            SectionHeader { Layout.fillWidth: true; text: "Detected Daemons"; showLine: false }
            CircleIconButton {
                icon: "refresh"
                onClicked: { NetworkService.redetect(); BluetoothService.redetect(); }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theme.fontScale)
            ThemedIcon { name: "wifi"; size: Theme.menuIconSize; color: Theme.accent }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                StyledText { text: "Wi-Fi: " + NetworkService.backendLabel; font.weight: Font.Bold; font.pixelSize: Theme.menuFontSizeSmall }
                StyledText {
                    text: NetworkService.daemonPath || "Not detected"
                    dim: true; elide: Text.ElideMiddle
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * Theme.fontScale)
            ThemedIcon { name: "bluetooth"; size: Theme.menuIconSize; color: Theme.accent }
            ColumnLayout {
                Layout.fillWidth: true; spacing: 1
                StyledText { text: "Bluetooth: " + BluetoothService.backendLabel; font.weight: Font.Bold; font.pixelSize: Theme.menuFontSizeSmall }
                StyledText {
                    text: BluetoothService.daemonPath || "Not detected"
                    dim: true; elide: Text.ElideMiddle
                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                }
            }
        }
    }

    // ── 2. Shell Keybinds (view, customize, capture or type) ────
    MenuCard {
        groupPos: "middle"
        spacing: Math.round(Theme.menuSpacing * 0.6)

        RowLayout {
            Layout.fillWidth: true
            SectionHeader { Layout.fillWidth: true; text: "Keybinds"; showLine: false }
            CircleIconButton {
                icon: "refresh"
                enabled: KeybindService.hasCustom
                onClicked: {
                    root._stopEditing();
                    KeybindService.resetAll();
                }
            }
        }

        StyledText {
            visible: MangoService.isStacking
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Stacking layout active — Super + 1–9 opens pinned dock apps (./cfg/stacking.conf)."
            dim: true
            font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
        }

        Repeater {
            model: KeybindService.actions

            delegate: ColumnLayout {
                id: kbRow
                required property var modelData
                readonly property string actionId: modelData.id
                readonly property bool isEditing: root.editingId === kbRow.actionId
                readonly property string curBind: KeybindService.currentBind(kbRow.actionId)
                readonly property string shownBind: KeybindService.effectiveBind(kbRow.actionId)

                Layout.fillWidth: true
                spacing: Math.round(4 * Theme.fontScale)

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(30 * Theme.fontScale)
                    radius: Math.max(6, Math.min(10, Theme.badgeRadius))
                    color: kbRow.isEditing ? Qt.alpha(Theme.badgeFill, 0.16)
                         : rowMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: kbRow.isEditing ? 1 : 0
                    border.color: Theme.badgeFill

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(10 * Theme.fontScale)
                        anchors.rightMargin: Math.round(6 * Theme.fontScale)
                        spacing: Math.round(8 * Theme.fontScale)

                        StyledText {
                            Layout.fillWidth: true
                            text: kbRow.modelData.label
                            font.pixelSize: Theme.menuFontSizeSmall
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            implicitWidth: keyLbl.implicitWidth + Math.round(12 * Theme.fontScale)
                            implicitHeight: Math.round(21 * Theme.fontScale)
                            radius: Math.max(5, Math.min(8, Theme.badgeRadius))
                            color: kbRow.isEditing ? Theme.badgeFill : Theme.cardBg
                            border.width: 1
                            border.color: kbRow.isEditing ? Theme.badgeFill : Theme.cardBorder

                            StyledText {
                                id: keyLbl
                                anchors.centerIn: parent
                                text: kbRow.isEditing ? "Editing…" : KeybindService.formatCombo(kbRow.shownBind)
                                color: kbRow.isEditing ? Theme.badgeFg : (kbRow.shownBind === "" ? Theme.textFaint : Theme.accent)
                                font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                font.weight: Font.Bold
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root._startEditing(kbRow.actionId)
                    }
                }

                // Inline live-capture + manual entry editor when this row is selected
                Rectangle {
                    id: editorBox
                    visible: kbRow.isEditing
                    Layout.fillWidth: true
                    implicitHeight: edCol.implicitHeight + Math.round(12 * Theme.fontScale)
                    radius: Math.max(6, Math.min(10, Theme.badgeRadius))
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.cardBorder

                    ColumnLayout {
                        id: edCol
                        anchors.fill: parent
                        anchors.margins: Math.round(6 * Theme.fontScale)
                        spacing: Math.round(5 * Theme.fontScale)

                        // Live key capture area (focused automatically on open)
                        Rectangle {
                            id: captureBox
                            Layout.fillWidth: true
                            implicitHeight: Math.round(26 * Theme.fontScale)
                            radius: Math.max(5, Math.min(8, Theme.badgeRadius))
                            color: captureBox.activeFocus ? Qt.alpha(Theme.badgeFill, 0.22) : Theme.surface
                            border.width: 1
                            border.color: captureBox.activeFocus ? Theme.badgeFill : Theme.cardBorder
                            focus: kbRow.isEditing

                            onVisibleChanged: {
                                if (visible) Qt.callLater(() => { if (captureBox && kbRow.isEditing) captureBox.forceActiveFocus(); });
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: captureBox.activeFocus ? "Press keys… (Esc cancels)" : "Click here to capture keys"
                                color: captureBox.activeFocus ? Theme.text : Theme.textDim
                                font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: captureBox.forceActiveFocus()
                            }

                            Keys.onPressed: event => {
                                if (event.isAutoRepeat) { event.accepted = true; return; }
                                if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta) {
                                    root._superDown = true;
                                    root._comboUsed = false;
                                    event.accepted = true;
                                    return;
                                }
                                if (event.key === Qt.Key_Control || event.key === Qt.Key_Shift || event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr) {
                                    event.accepted = true;
                                    return;
                                }
                                if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                                    root._stopEditing();
                                    event.accepted = true;
                                    return;
                                }
                                if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) && event.modifiers === Qt.NoModifier) {
                                    KeybindService.setBind(kbRow.actionId, "");
                                    root._stopEditing();
                                    event.accepted = true;
                                    return;
                                }
                                root._comboUsed = true;
                                const combo = KeybindService.comboFromKeyEvent(event);
                                if (combo !== "") {
                                    if (KeybindService.setBind(kbRow.actionId, combo))
                                        root._stopEditing();
                                }
                                event.accepted = true;
                            }

                            Keys.onReleased: event => {
                                if (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta) {
                                    if (root._superDown && !root._comboUsed) {
                                        if (KeybindService.setBind(kbRow.actionId, "SUPER+Super_L"))
                                            root._stopEditing();
                                    }
                                    root._superDown = false;
                                    root._comboUsed = false;
                                    event.accepted = true;
                                }
                            }
                        }

                        // Manual entry row (for shortcuts already grabbed by MangoWM)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(5 * Theme.fontScale)

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(24 * Theme.fontScale)
                                radius: Math.max(5, Math.min(8, Theme.badgeRadius))
                                color: Theme.surface
                                border.width: 1
                                border.color: manualInput.activeFocus ? Theme.badgeFill : Theme.cardBorder

                                TextInput {
                                    id: manualInput
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(8 * Theme.fontScale)
                                    anchors.rightMargin: Math.round(8 * Theme.fontScale)
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    selectByMouse: true
                                    text: kbRow.curBind
                                    color: Theme.text
                                    selectionColor: Theme.badgeFill
                                    selectedTextColor: Theme.badgeFg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                    font.weight: Theme.fontWeight
                                    onAccepted: {
                                        if (KeybindService.setBind(kbRow.actionId, manualInput.text))
                                            root._stopEditing();
                                    }
                                    Keys.onEscapePressed: event => {
                                        root._stopEditing();
                                        event.accepted = true;
                                    }
                                }

                                StyledText {
                                    anchors.fill: manualInput
                                    visible: manualInput.text === "" && !manualInput.activeFocus
                                    text: "SUPER+SHIFT+s"
                                    color: Theme.textFaint
                                    font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
                                }
                            }

                            MenuButton {
                                Layout.fillWidth: false
                                implicitHeight: Math.round(24 * Theme.fontScale)
                                implicitWidth: Math.round(54 * Theme.fontScale)
                                horizontalAlignment: Qt.AlignHCenter
                                text: "Unbind"
                                onClicked: {
                                    KeybindService.setBind(kbRow.actionId, "");
                                    root._stopEditing();
                                }
                            }

                            MenuButton {
                                Layout.fillWidth: false
                                implicitHeight: Math.round(24 * Theme.fontScale)
                                implicitWidth: Math.round(48 * Theme.fontScale)
                                horizontalAlignment: Qt.AlignHCenter
                                text: "Reset"
                                onClicked: {
                                    KeybindService.resetBind(kbRow.actionId);
                                    root._stopEditing();
                                }
                            }
                        }
                    }
                }
            }
        }

        StyledText {
            visible: KeybindService.lastError !== ""
            Layout.fillWidth: true
            text: KeybindService.lastError
            color: Theme.urgent
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }
    }

    // ── 3. Configuration & Export ───────────────────────────────
    MenuCard {
        groupPos: "middle"
        SectionHeader { text: "Configuration" }

        StyledText {
            Layout.fillWidth: true
            text: ConfigService.configPath
            dim: true
            font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
            elide: Text.ElideMiddle
        }

        StyledText {
            Layout.fillWidth: true
            text: "Export saves settings, custom themes, and keybinds (pinned dock apps stay local)."
            dim: true
            font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1)
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.menuSpacing

            MenuButton {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                text: "Copy Path"
                onClicked: ConfigService.copyConfigPath()
            }
            MenuButton {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                text: "Export"
                onClicked: ConfigService.exportConfig("", false)
            }
        }

        StyledText {
            visible: ConfigService.shareStatus !== ""
            Layout.fillWidth: true
            text: ConfigService.shareStatus
            color: Theme.accent
            font.pixelSize: Theme.menuFontSizeSmall
            wrapMode: Text.WordWrap
        }
    }

    // ── 4. Reset to Defaults ────────────────────────────────────
    MenuCard {
        groupPos: "bottom"
        MenuButton {
            Layout.fillWidth: true
            icon: "refresh"
            danger: true
            highlighted: root.confirmReset
            horizontalAlignment: Qt.AlignHCenter
            text: root.confirmReset ? "Click again to reset" : "Reset to Defaults"
            onClicked: {
                if (root.confirmReset) {
                    root.confirmReset = false;
                    resetTimer.stop();
                    root._stopEditing();
                    ConfigService.resetDefaults();
                } else {
                    root.confirmReset = true;
                    resetTimer.restart();
                }
            }
        }
    }
}
