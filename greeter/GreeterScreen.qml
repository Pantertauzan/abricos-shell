import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

// Full-screen per-monitor login surface:
//   - Matching wallpaper blurred via QtQuick.Effects.MultiEffect until logged in
//   - Large TIME + date at top center
//   - Centered LoginCard (Session type, Username, Password) on active screen
//   - Power button in bottom-left corner
PanelWindow {
    id: win

    property var targetScreen: null
    property bool isPrimary: true
    readonly property date now: wallClock.date
    readonly property real _dpr: Math.max(1, win.targetScreen?.devicePixelRatio ?? 1)
    signal focusRequested()

    screen: win.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-greeter"
    WlrLayershell.keyboardFocus: win.isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: GreeterTheme.colorIslandBg

    onIsPrimaryChanged: { if (!win.isPrimary) { powerMenu.close(); loginCard.showSessions = false; } }
    Connections {
        target: GreeterAuth
        function onBusyChanged() { if (GreeterAuth.busy && win.isPrimary) fgItem.forceActiveFocus(); }
    }

    SystemClock { id: wallClock; enabled: win.isPrimary; precision: SystemClock.Minutes }

    // Fallback gradient when no wallpaper image is available
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: GreeterTheme.colorIslandBg }
            GradientStop { position: 1.0; color: GreeterTheme.colorCardBg }
        }
    }

    // Source wallpaper (hidden; rendered blurred through MultiEffect below)
    Image {
        id: wallImg
        anchors.fill: parent
        visible: false
        source: GreeterTheme.wallpaperUrl
        sourceSize.width: Math.max(1, Math.round((win.targetScreen?.width ?? 1920) * win._dpr))
        sourceSize.height: Math.max(1, Math.round((win.targetScreen?.height ?? 1080) * win._dpr))
        cache: false
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    // Blurred wallpaper — stays blurred while logging in, smoothly unblurs on authentication
    MultiEffect {
        anchors.fill: parent
        visible: wallImg.status === Image.Ready
        source: wallImg.status === Image.Ready ? wallImg : null
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: GreeterAuth.authenticated ? 0.0 : 0.9
        Behavior on blur { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
    }

    // Subtle dark scrim for legibility while blurred; clears on login
    Rectangle {
        anchors.fill: parent
        color: GreeterTheme.colorIslandBg
        opacity: GreeterAuth.authenticated ? 0.0 : 0.28
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    }

    // Clicking background moves login focus on multi-monitor setups and closes popovers
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (!win.isPrimary) win.focusRequested();
            powerMenu.close();
            loginCard.showSessions = false;
        }
    }

    // Main foreground container (shown on the chosen login monitor; fades out as wallpaper unblurs)
    Item {
        id: fgItem
        anchors.fill: parent
        visible: win.isPrimary
        focus: win.isPrimary
        opacity: GreeterAuth.authenticated ? 0.0 : 1.0
        scale: GreeterAuth.authenticated ? 1.03 : 1.0

        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale   { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: {
            if (powerMenu.expanded) powerMenu.close();
            else if (loginCard.showSessions) loginCard.showSessions = false;
            else if (!GreeterAuth.greetdAvailable) Qt.quit();
        }

        // ── Top center: TIME & date ─────────────────────────────
        ColumnLayout {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.round(parent.height * 0.13)
            spacing: Math.round(4 * GreeterTheme.fontScale)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(win.now, "HH:mm")
                color: GreeterTheme.text
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.clockSize
                font.weight: Font.Bold
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: GreeterTheme.formatLongDate(win.now)
                color: GreeterTheme.textDim
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSizeLarge
                font.weight: Font.Medium
            }
        }

        // ── Center: Login card ──────────────────────────────────
        LoginCard {
            id: loginCard
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: Math.round(28 * GreeterTheme.fontScale)
        }

        // ── Bottom-left: Power button + popover ─────────────────
        PowerPopover {
            id: powerMenu
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(26 * GreeterTheme.fontScale)
        }

        // Preview-only hint (never shown under real greetd)
        Rectangle {
            visible: !GreeterAuth.greetdAvailable
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(24 * GreeterTheme.fontScale)
            implicitWidth: prevTxt.implicitWidth + 20
            implicitHeight: prevTxt.implicitHeight + 12
            radius: GreeterTheme.fieldRadius
            color: GreeterTheme.panelBg
            border.width: 1
            border.color: GreeterTheme.border

            Text {
                id: prevTxt
                anchors.centerIn: parent
                text: "Preview mode · press Esc to close"
                color: GreeterTheme.textDim
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSizeSmall
            }
        }
    }

    // Soft dark fade right before greetd hands off to the user compositor (prevents jarring cut)
    Rectangle {
        anchors.fill: parent
        color: GreeterTheme.fadeBg
        opacity: GreeterAuth.exiting ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 130; easing.type: Easing.InCubic }
        }
    }
}
