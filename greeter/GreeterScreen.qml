import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."

// Full-screen per-monitor login surface styled after the minimalist centered-avatar template:
//   - Crisp synced wallpaper (no blur) with light theme scrim
//   - Centered frameless avatar + display name + password pill + arrow submit
//   - Bottom-left floating SessionPopover
//   - Bottom-right minimalist PowerPopover (no keyboard layout or language module)
PanelWindow {
    id: win

    property var targetScreen: null
    property bool isPrimary: true
    readonly property real _dpr: Math.max(1, win.targetScreen?.devicePixelRatio ?? 1)
    signal focusRequested()

    screen: win.targetScreen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "abricos-greeter"
    WlrLayershell.keyboardFocus: win.isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: GreeterTheme.colorIslandBg

    onIsPrimaryChanged: {
        if (!win.isPrimary) {
            powerMenu.close();
            sessionMenu.close();
            loginCard.cancelUserEdit();
        }
    }
    Connections {
        target: GreeterAuth
        function onBusyChanged() { if (GreeterAuth.busy && win.isPrimary) fgItem.forceActiveFocus(); }
    }

    // Fallback gradient when no wallpaper image is available
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: GreeterTheme.colorIslandBg }
            GradientStop { position: 1.0; color: GreeterTheme.colorCardBg }
        }
    }

    // Crisp wallpaper synced from the active shell theme (no blur)
    Image {
        id: wallImg
        anchors.fill: parent
        visible: status === Image.Ready
        source: GreeterTheme.wallpaperUrl
        sourceSize.width: Math.max(1, Math.round((win.targetScreen?.width ?? 1920) * win._dpr))
        sourceSize.height: Math.max(1, Math.round((win.targetScreen?.height ?? 1080) * win._dpr))
        cache: false
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }

    // Light theme-tinted scrim for legibility over bright or busy wallpapers; clears on login
    Rectangle {
        anchors.fill: parent
        color: GreeterTheme.colorIslandBg
        opacity: GreeterAuth.authenticated ? 0.0 : 0.16
        Behavior on opacity { enabled: GreeterTheme.animEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    }

    // Clicking background moves login focus on multi-monitor setups and closes popovers
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (!win.isPrimary) win.focusRequested();
            powerMenu.close();
            sessionMenu.close();
            loginCard.cancelUserEdit();
        }
    }

    // Main foreground container (shown on the chosen login monitor)
    Item {
        id: fgItem
        anchors.fill: parent
        visible: win.isPrimary
        focus: win.isPrimary
        opacity: GreeterAuth.authenticated ? 0.0 : 1.0
        scale: GreeterAuth.authenticated ? 1.02 : 1.0

        Behavior on opacity { enabled: GreeterTheme.animEnabled; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on scale   { enabled: GreeterTheme.animEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: {
            if (powerMenu.expanded) powerMenu.close();
            else if (sessionMenu.expanded) sessionMenu.close();
            else if (!GreeterAuth.greetdAvailable) Qt.quit();
        }

        // ── Center: Frameless avatar + name + password pill ─────
        LoginCard {
            id: loginCard
            anchors.centerIn: parent
        }

        // ── Bottom-left: Session selector popover ───────────────
        SessionPopover {
            id: sessionMenu
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(24 * GreeterTheme.fontScale)
            onPicked: loginCard.focusPassword()
        }

        // ── Bottom-right: Power button + popover ────────────────
        PowerPopover {
            id: powerMenu
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(24 * GreeterTheme.fontScale)
        }

        // Preview-only hint at top-right (never shown under real greetd)
        Rectangle {
            visible: !GreeterAuth.greetdAvailable
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: Math.round(20 * GreeterTheme.fontScale)
            implicitWidth: prevTxt.implicitWidth + 20
            implicitHeight: prevTxt.implicitHeight + 12
            radius: Math.max(8, GreeterTheme.fieldRadius)
            color: GreeterTheme.pillBg
            border.width: 1
            border.color: GreeterTheme.border

            Text {
                id: prevTxt
                anchors.centerIn: parent
                text: "Preview mode · press Esc to close"
                color: GreeterTheme.textDim
                font.family: GreeterTheme.fontFamily
                font.pixelSize: GreeterTheme.fontSizeSmall
                font.weight: Font.DemiBold
            }
        }
    }

    // Soft dark fade right before greetd hands off to the user compositor
    Rectangle {
        anchors.fill: parent
        color: GreeterTheme.fadeBg
        opacity: GreeterAuth.exiting ? 1.0 : 0.0

        Behavior on opacity {
            enabled: GreeterTheme.animEnabled
            NumberAnimation { duration: 130; easing.type: Easing.InCubic }
        }
    }
}
