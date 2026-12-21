import QtQuick
import QtQuick.Layouts
import "."

// Centered login card:
//   1. Session type: selector pill (SessionPickerRow)
//   2. Username:     editable text pill (pre-filled; Tab/Enter advances to Password)
//   3. Password:     masked input pill + themed submit button (Enter logs in)
Rectangle {
    id: root

    property alias showSessions: sessionRow.expanded
    readonly property int rowH: Math.round(40 * GreeterTheme.fontScale)
    readonly property int labelW: Math.round(108 * GreeterTheme.fontScale)

    function focusPrimary() {
        if (userInput.text.trim() === "") userInput.forceActiveFocus();
        else passInput.forceActiveFocus();
    }

    function doSubmit() {
        if (GreeterAuth.busy || GreeterAuth.authenticated) return;
        root.showSessions = false;
        const secret = passInput.text;
        passInput.text = "";
        GreeterAuth.submit(userInput.text, secret);
    }

    implicitWidth: Math.round(420 * GreeterTheme.fontScale)
    implicitHeight: cardCol.implicitHeight + Math.round(44 * GreeterTheme.fontScale)
    radius: GreeterTheme.cardRadius
    color: GreeterTheme.panelBg
    border.width: GreeterTheme.thinBorder
    border.color: GreeterTheme.border

    Connections {
        target: GreeterAuth
        function onClearPassword() {
            passInput.text = "";
            if (root.visible && !GreeterAuth.busy) passInput.forceActiveFocus();
        }
        function onUsernameChanged() {
            if (GreeterAuth.username === "") return;
            const wasEmpty = userInput.text.trim() === "";
            if (!userInput.activeFocus || wasEmpty) {
                userInput.text = GreeterAuth.username;
                if (wasEmpty && root.visible && !GreeterAuth.busy)
                    passInput.forceActiveFocus();
            }
        }
    }

    Component.onCompleted: {
        if (GreeterAuth.username !== "") userInput.text = GreeterAuth.username;
        if (visible) focusTimer.restart();
    }
    onVisibleChanged: {
        if (visible) focusTimer.restart();
        else passInput.text = "";
    }
    Timer { id: focusTimer; interval: 80; onTriggered: root.focusPrimary() }

    ColumnLayout {
        id: cardCol
        anchors.left: parent.left; anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Math.round(22 * GreeterTheme.fontScale)
        spacing: Math.round(10 * GreeterTheme.fontScale)

        SessionPickerRow {
            id: sessionRow
            rowHeight: root.rowH
            labelWidth: root.labelW
            onPicked: passInput.forceActiveFocus()
        }

        // ── Row 2: Username ─────────────────────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: root.rowH
            radius: GreeterTheme.fieldRadius
            color: userInput.activeFocus ? GreeterTheme.fieldFocusBg : GreeterTheme.fieldBg
            border.width: userInput.activeFocus ? 2 : 1
            border.color: userInput.activeFocus ? GreeterTheme.badgeFill : GreeterTheme.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(12 * GreeterTheme.fontScale)
                anchors.rightMargin: Math.round(10 * GreeterTheme.fontScale)
                spacing: Math.round(8 * GreeterTheme.fontScale)

                Text {
                    Layout.preferredWidth: root.labelW
                    text: "Username:"
                    color: GreeterTheme.textDim
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    font.weight: Font.Medium
                }
                TextInput {
                    id: userInput
                    Layout.fillWidth: true
                    enabled: !GreeterAuth.busy
                    color: GreeterTheme.text
                    selectionColor: GreeterTheme.badgeFill
                    selectedTextColor: GreeterTheme.badgeFg
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    clip: true
                    KeyNavigation.tab: passInput
                    onAccepted: passInput.forceActiveFocus()
                }
            }
        }

        // ── Row 3: Password + submit button ─────────────────────
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: root.rowH
            radius: GreeterTheme.fieldRadius
            color: passInput.activeFocus ? GreeterTheme.fieldFocusBg : GreeterTheme.fieldBg
            border.width: passInput.activeFocus ? 2 : 1
            border.color: GreeterAuth.statusIsError ? GreeterTheme.urgent
                        : passInput.activeFocus ? GreeterTheme.badgeFill : GreeterTheme.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(12 * GreeterTheme.fontScale)
                anchors.rightMargin: Math.round(5 * GreeterTheme.fontScale)
                spacing: Math.round(8 * GreeterTheme.fontScale)

                Text {
                    Layout.preferredWidth: root.labelW
                    text: GreeterAuth.promptLabel + ":"
                    color: GreeterTheme.textDim
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                TextInput {
                    id: passInput
                    Layout.fillWidth: true
                    enabled: !GreeterAuth.busy
                    echoMode: GreeterAuth.echoPrompt ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    color: GreeterTheme.text
                    selectionColor: GreeterTheme.badgeFill
                    selectedTextColor: GreeterTheme.badgeFg
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    clip: true
                    KeyNavigation.backtab: userInput
                    onAccepted: root.doSubmit()
                }
                Rectangle {
                    implicitWidth: Math.round(30 * GreeterTheme.fontScale)
                    implicitHeight: implicitWidth
                    radius: Math.max(6, GreeterTheme.fieldRadius - 3)
                    color: submitArea.containsMouse ? Qt.lighter(GreeterTheme.badgeFill, 1.1) : GreeterTheme.badgeFill
                    opacity: GreeterAuth.busy ? 0.55 : 1.0

                    GreeterIcon {
                        anchors.centerIn: parent
                        name: GreeterAuth.busy ? "refresh" : "chevron-right"
                        size: Math.round(15 * GreeterTheme.fontScale)
                        color: GreeterTheme.badgeFg
                    }
                    MouseArea {
                        id: submitArea
                        anchors.fill: parent; enabled: !GreeterAuth.busy
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.doSubmit()
                    }
                }
            }
        }

        // ── Status / error feedback ─────────────────────────────
        Text {
            visible: GreeterAuth.statusMessage !== ""
            Layout.fillWidth: true
            Layout.topMargin: 2
            horizontalAlignment: Text.AlignHCenter
            text: GreeterAuth.statusMessage
            color: GreeterAuth.statusIsError ? GreeterTheme.urgent : GreeterTheme.accent
            font.family: GreeterTheme.fontFamily
            font.pixelSize: GreeterTheme.fontSizeSmall
            wrapMode: Text.WordWrap
        }
    }
}
