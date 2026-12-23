import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "."

// Frameless centered login block floating directly over the wallpaper:
//   1. Circular user avatar (with monogram fallback)
//   2. Bold display name (click to switch/edit username)
//   3. Compact password pill with lock icon + submit arrow button
Item {
    id: root

    property bool editingUser: false

    function focusPassword() {
        passInput.forceActiveFocus();
    }

    function cancelUserEdit() {
        if (userInput.text.trim() !== "") {
            root.editingUser = false;
            GreeterAuth.username = userInput.text.trim();
        }
    }

    function focusPrimary() {
        if (userInput.text.trim() === "") {
            root.editingUser = true;
            userInput.forceActiveFocus();
        } else {
            passInput.forceActiveFocus();
        }
    }

    function doSubmit() {
        if (GreeterAuth.busy || GreeterAuth.authenticated) return;
        const user = userInput.text.trim();
        if (user === "") {
            root.editingUser = true;
            userInput.forceActiveFocus();
            return;
        }
        root.editingUser = false;
        const secret = passInput.text;
        passInput.text = "";
        GreeterAuth.submit(user, secret);
    }

    implicitWidth: col.implicitWidth
    implicitHeight: col.implicitHeight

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
                if (wasEmpty && root.visible && !GreeterAuth.busy) {
                    root.editingUser = false;
                    passInput.forceActiveFocus();
                }
            }
        }
    }

    Component.onCompleted: {
        if (GreeterAuth.username !== "") userInput.text = GreeterAuth.username;
        if (visible) focusTimer.restart();
    }
    onVisibleChanged: {
        if (visible) focusTimer.restart();
        else { passInput.text = ""; root.editingUser = false; }
    }
    Timer { id: focusTimer; interval: 80; onTriggered: root.focusPrimary() }

    ColumnLayout {
        id: col
        anchors.centerIn: parent
        spacing: 0

        // ── 1. Circular User Avatar ─────────────────────────────
        ClippingRectangle {
            id: avatarFrame
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Math.round(112 * GreeterTheme.fontScale)
            implicitHeight: implicitWidth
            radius: Math.round(implicitWidth / 2)
            color: GreeterTheme.pillBg
            border.width: 2
            border.color: Qt.alpha(GreeterTheme.accent, 0.65)

            Image {
                id: avatarImg
                anchors.fill: parent
                visible: status === Image.Ready
                source: GreeterAuth.userAvatarUrl
                sourceSize.width: Math.round(avatarFrame.implicitWidth * 2)
                sourceSize.height: Math.round(avatarFrame.implicitHeight * 2)
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
                cache: false
            }

            Text {
                anchors.centerIn: parent
                visible: avatarImg.status !== Image.Ready
                text: (GreeterAuth.displayName || "?").charAt(0).toUpperCase()
                color: GreeterTheme.text
                font.family: GreeterTheme.fontFamily
                font.pixelSize: Math.round(44 * GreeterTheme.fontScale)
                font.weight: Font.Bold
            }

            MouseArea {
                anchors.fill: parent
                enabled: !GreeterAuth.busy && !GreeterAuth.authenticated
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.editingUser = !root.editingUser;
                    if (root.editingUser) userInput.forceActiveFocus();
                    else passInput.forceActiveFocus();
                }
            }
        }

        // ── 2. Display Name / Inline Username Switcher ──────────
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(12 * GreeterTheme.fontScale)
            implicitWidth: Math.max(nameText.implicitWidth + 16, Math.round(240 * GreeterTheme.fontScale))
            implicitHeight: root.editingUser || userInput.text.trim() === ""
                ? Math.round(34 * GreeterTheme.fontScale)
                : nameText.implicitHeight + 4

            Text {
                id: nameText
                anchors.centerIn: parent
                visible: !root.editingUser && userInput.text.trim() !== ""
                text: GreeterAuth.displayName
                color: GreeterTheme.text
                style: Text.Raised
                styleColor: Qt.alpha("#000000", 0.55)
                font.family: GreeterTheme.fontFamily
                font.pixelSize: Math.round(18 * GreeterTheme.fontScale)
                font.weight: Font.Bold

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    enabled: !GreeterAuth.busy && !GreeterAuth.authenticated
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.editingUser = true;
                        userInput.forceActiveFocus();
                        userInput.selectAll();
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                visible: root.editingUser || userInput.text.trim() === ""
                width: Math.round(240 * GreeterTheme.fontScale)
                height: Math.round(34 * GreeterTheme.fontScale)
                radius: Math.max(8, Math.min(Math.round(height / 2), GreeterTheme.fieldRadius))
                color: userInput.activeFocus ? GreeterTheme.pillHoverBg : GreeterTheme.pillBg
                border.width: userInput.activeFocus ? 2 : 1
                border.color: userInput.activeFocus ? GreeterTheme.badgeFill : GreeterTheme.border

                TextInput {
                    id: userInput
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(14 * GreeterTheme.fontScale)
                    anchors.rightMargin: Math.round(14 * GreeterTheme.fontScale)
                    verticalAlignment: TextInput.AlignVCenter
                    horizontalAlignment: TextInput.AlignHCenter
                    enabled: !GreeterAuth.busy
                    color: GreeterTheme.text
                    selectionColor: GreeterTheme.badgeFill
                    selectedTextColor: GreeterTheme.badgeFg
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    font.weight: Font.DemiBold
                    clip: true
                    KeyNavigation.tab: passInput
                    onAccepted: {
                        const u = userInput.text.trim();
                        if (u !== "") {
                            GreeterAuth.username = u;
                            root.editingUser = false;
                            passInput.forceActiveFocus();
                        }
                    }
                    Keys.onEscapePressed: event => {
                        if (userInput.text.trim() !== "") {
                            root.editingUser = false;
                            passInput.forceActiveFocus();
                            event.accepted = true;
                        } else {
                            event.accepted = false;
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: userInput.text === ""
                    text: "Username"
                    color: GreeterTheme.textDim
                    font.family: GreeterTheme.fontFamily
                    font.pixelSize: GreeterTheme.fontSize
                    font.italic: true
                }
            }
        }

        // Optional compact user chips when multiple accounts exist and user editor is open
        Row {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(6 * GreeterTheme.fontScale)
            visible: root.editingUser && GreeterAuth.users.length > 1
            spacing: Math.round(6 * GreeterTheme.fontScale)

            Repeater {
                model: GreeterAuth.users

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isCur: GreeterAuth.username === modelData.username

                    implicitWidth: chipTxt.implicitWidth + Math.round(16 * GreeterTheme.fontScale)
                    implicitHeight: Math.round(24 * GreeterTheme.fontScale)
                    radius: Math.round(implicitHeight / 2)
                    color: isCur ? GreeterTheme.badgeFill : (chipArea.containsMouse ? GreeterTheme.pillHoverBg : GreeterTheme.pillBg)
                    border.width: 1
                    border.color: isCur ? GreeterTheme.badgeFill : GreeterTheme.border

                    Text {
                        id: chipTxt
                        anchors.centerIn: parent
                        text: modelData.display || modelData.username
                        color: isCur ? GreeterTheme.badgeFg : GreeterTheme.text
                        font.family: GreeterTheme.fontFamily
                        font.pixelSize: Math.round(11 * GreeterTheme.fontScale)
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            userInput.text = modelData.username;
                            GreeterAuth.username = modelData.username;
                            root.editingUser = false;
                            passInput.forceActiveFocus();
                        }
                    }
                }
            }
        }

        // ── 3. Password Pill + Submit Arrow ─────────────────────
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(12 * GreeterTheme.fontScale)
            spacing: Math.round(8 * GreeterTheme.fontScale)

            Rectangle {
                id: passPill
                readonly property int pillRadius: Math.max(8, Math.min(Math.round(implicitHeight / 2), GreeterTheme.fieldRadius))

                implicitWidth: Math.round(240 * GreeterTheme.fontScale)
                implicitHeight: Math.round(38 * GreeterTheme.fontScale)
                radius: pillRadius
                color: passInput.activeFocus ? GreeterTheme.pillHoverBg : GreeterTheme.pillBg
                border.width: passInput.activeFocus || GreeterAuth.statusIsError ? 2 : 1
                border.color: GreeterAuth.statusIsError ? GreeterTheme.urgent
                            : passInput.activeFocus ? GreeterTheme.badgeFill : GreeterTheme.border

                Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 120 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(13 * GreeterTheme.fontScale)
                    anchors.rightMargin: Math.round(13 * GreeterTheme.fontScale)
                    spacing: Math.round(8 * GreeterTheme.fontScale)

                    GreeterIcon {
                        name: "lock"
                        size: Math.round(14 * GreeterTheme.fontScale)
                        color: GreeterAuth.statusIsError ? GreeterTheme.urgent : GreeterTheme.textDim
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        TextInput {
                            id: passInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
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

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: passInput.text === ""
                            text: GreeterAuth.promptLabel || "Password"
                            color: GreeterTheme.textDim
                            font.family: GreeterTheme.fontFamily
                            font.pixelSize: GreeterTheme.fontSize
                            font.italic: true
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            Rectangle {
                readonly property bool lit: submitArea.containsMouse || passInput.text.length > 0

                implicitWidth: Math.round(38 * GreeterTheme.fontScale)
                implicitHeight: implicitWidth
                radius: passPill.pillRadius
                color: lit ? GreeterTheme.badgeFill : GreeterTheme.pillBg
                border.width: 1
                border.color: lit ? GreeterTheme.badgeFill : GreeterTheme.border
                opacity: GreeterAuth.busy ? 0.55 : 1.0

                Behavior on color { enabled: GreeterTheme.animEnabled; ColorAnimation { duration: 120 } }

                GreeterIcon {
                    anchors.centerIn: parent
                    name: GreeterAuth.busy ? "refresh" : "chevron-right"
                    size: Math.round(16 * GreeterTheme.fontScale)
                    color: parent.lit ? GreeterTheme.badgeFg : GreeterTheme.text
                }

                MouseArea {
                    id: submitArea
                    anchors.fill: parent
                    enabled: !GreeterAuth.busy
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.doSubmit()
                }
            }
        }

        // ── 4. Status / Error Feedback ──────────────────────────
        Text {
            visible: GreeterAuth.statusMessage !== ""
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(10 * GreeterTheme.fontScale)
            Layout.maximumWidth: Math.round(320 * GreeterTheme.fontScale)
            horizontalAlignment: Text.AlignHCenter
            text: GreeterAuth.statusMessage
            color: GreeterAuth.statusIsError ? GreeterTheme.urgent : GreeterTheme.accent
            style: Text.Raised
            styleColor: Qt.alpha("#000000", 0.65)
            font.family: GreeterTheme.fontFamily
            font.pixelSize: GreeterTheme.fontSizeSmall
            font.weight: Font.DemiBold
            wrapMode: Text.WordWrap
        }
    }
}
