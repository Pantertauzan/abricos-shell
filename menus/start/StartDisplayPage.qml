import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../services"
import "../../components"
import "../settings"

// Login & Display page for StartMenu:
//   Card 1: Login target & sync action
//   Card 2: Skip login screen (auto-login) toggle + Default user configuration
//   Card 3: Login Screen Display monitor picker
ColumnLayout {
    id: root

    property string currentScreenName: ""
    readonly property string selectedMonitor: String(ConfigService.options.greeterMonitor ?? "").trim()
    readonly property bool autoLogin: !!ConfigService.options.greeterAutoLogin
    readonly property string currentUser: Quickshell.env("USER") || ""
    readonly property string defaultUser: String(ConfigService.options.greeterDefaultUser ?? "").trim()
    readonly property string effectiveUser: defaultUser !== "" ? defaultUser : currentUser
    readonly property bool selectedConnected: {
        if (root.selectedMonitor === "") return true;
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++)
            if (list[i].name === root.selectedMonitor) return true;
        return false;
    }

    function pickMonitor(name) {
        ConfigService.set("greeterMonitor", name);
        ConfigService.saveNow(); GreeterSyncService.syncNow();
    }
    function setAutoLogin(on) {
        if (on && root.defaultUser === "" && root.currentUser !== "")
            ConfigService.set("greeterDefaultUser", root.currentUser);
        ConfigService.set("greeterAutoLogin", !!on);
        ConfigService.saveNow(); GreeterSyncService.applyAutoLogin();
    }
    function commitDefaultUser(raw) {
        ConfigService.set("greeterDefaultUser", String(raw ?? "").trim());
        ConfigService.saveNow();
        if (root.autoLogin) GreeterSyncService.applyAutoLogin(); else GreeterSyncService.syncNow();
    }
    function screenLabel(s) {
        const name = String(s?.name ?? "Display"), model = String(s?.model ?? "").trim();
        const suffix = name === root.currentScreenName ? " (Current)" : "";
        return model !== "" && model !== name ? name + suffix + " · " + model : name + suffix;
    }
    function screenMeta(s) {
        const w = Math.round(Number(s?.width) || 0), h = Math.round(Number(s?.height) || 0);
        const dpr = Number(s?.devicePixelRatio) || 1;
        const base = w > 0 && h > 0 ? (w + "×" + h) : "";
        return dpr !== 1 ? (base !== "" ? base + " @" + dpr.toFixed(1) + "x" : dpr.toFixed(1) + "x") : base;
    }

    spacing: 0

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: body.implicitHeight
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, Math.max(0, contentHeight - height)))

        ColumnLayout {
            id: body
            width: parent.width
            spacing: Theme.menuSpacing

            // ── Card 1: Login Hero Banner & manual sync ─────────
            MenuBanner {
                compact: true
                icon: root.autoLogin ? "lock" : "monitor"
                title: "Login"
                subtitle: root.autoLogin
                    ? ("Auto-login · " + (root.effectiveUser || "user"))
                    : ("Login monitor · " + (root.selectedMonitor || "Auto"))
                trailing: [
                    Rectangle {
                        enabled: !GreeterSyncService.syncing
                        implicitWidth: syncRow.implicitWidth + Math.round(18 * Theme.fontScale)
                        implicitHeight: Math.round(30 * Theme.fontScale)
                        radius: implicitHeight / 2
                        color: syncArea.containsMouse ? Qt.alpha(Theme.badgeFg, 0.28) : Qt.alpha(Theme.badgeFg, 0.16)
                        opacity: enabled ? 1.0 : 0.55

                        RowLayout {
                            id: syncRow
                            anchors.centerIn: parent
                            spacing: Math.round(6 * Theme.fontScale)

                            ThemedIcon {
                                name: "refresh"
                                size: Math.round(14 * Theme.fontScale)
                                color: Theme.badgeFg
                            }
                            StyledText {
                                text: GreeterSyncService.syncing ? "Syncing…"
                                    : GreeterSyncService.syncCount > 0 ? "Synced" : "Sync"
                                font.pixelSize: Theme.menuFontSizeSmall
                                font.weight: Font.Bold
                                color: Theme.badgeFg
                            }
                        }

                        MouseArea {
                            id: syncArea
                            anchors.fill: parent
                            enabled: parent.enabled
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: GreeterSyncService.applyAutoLogin()
                        }
                    }
                ]
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.joinedGap

                // ── Card 2: Auto-Login & Default User ───────────────
                MenuCard {
                    groupPos: root.autoLogin ? "" : "top"
                    SectionHeader { text: "Login & User" }

                    SwitchRow {
                        Layout.fillWidth: true
                        label: "Skip login screen (auto-login)"
                        description: "Boot straight into your Wayland session as the default user"
                        checked: root.autoLogin
                        onToggled: c => root.setAutoLogin(c)
                    }

                    SettingsTextField {
                        id: userField
                        label: "Default user"
                        placeholder: root.currentUser !== "" ? ("e.g. " + root.currentUser) : "username"
                        text: root.defaultUser
                        onCommitted: t => root.commitDefaultUser(t)
                    }

                    MenuButton {
                        visible: root.currentUser !== "" && root.defaultUser !== root.currentUser
                        Layout.fillWidth: true; icon: "check"
                        text: "Use current user (" + root.currentUser + ")"
                        onClicked: root.commitDefaultUser(root.currentUser)
                    }

                    StyledText {
                        visible: GreeterSyncService.lastNote !== ""
                        Layout.fillWidth: true; wrapMode: Text.WordWrap
                        text: GreeterSyncService.lastNote
                        font.pixelSize: Theme.menuFontSizeSmall
                        color: GreeterSyncService.lastNote.indexOf("Permission") >= 0
                            || GreeterSyncService.lastNote.indexOf("requires") >= 0
                            ? Theme.urgent : Theme.accent
                    }
                }

                // ── Card 3: Monitor selection list (hidden when auto-login skips the login screen)
                MenuCard {
                    groupPos: "bottom"
                    visible: !root.autoLogin
                    SectionHeader { text: "Login Screen Display" }

                    MenuButton {
                        Layout.fillWidth: true; icon: "monitor"; text: "Auto (first detected)"
                        trailingText: root.selectedMonitor === "" ? "Active" : ""
                        highlighted: root.selectedMonitor === ""
                        onClicked: root.pickMonitor("")
                    }

                    Repeater {
                        model: Quickshell.screens

                        delegate: MenuButton {
                            required property var modelData
                            readonly property bool isPicked: root.selectedMonitor === modelData.name

                            Layout.fillWidth: true; icon: "monitor"
                            text: root.screenLabel(modelData); trailingText: root.screenMeta(modelData)
                            highlighted: isPicked
                            onClicked: root.pickMonitor(modelData.name)
                        }
                    }

                    MenuButton {
                        visible: root.selectedMonitor !== "" && !root.selectedConnected
                        Layout.fillWidth: true; icon: "monitor"; text: root.selectedMonitor
                        trailingText: "Disconnected"; highlighted: true
                        onClicked: root.pickMonitor("")
                    }
                }
            }
        }
    }
}
