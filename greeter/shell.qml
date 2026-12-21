import QtQuick
import Quickshell
import "."

// Entry point for Abricos Login Manager (greetd greeter).
// Launches one fullscreen surface per connected output; routes login UI & keyboard focus
// to GreeterTheme.loginMonitor (or first output when Auto / disconnected).
ShellRoot {
    id: root

    property var manualScreen: null
    readonly property var activeScreen: {
        const screens = Quickshell.screens;
        if (!screens || screens.length === 0)
            return null;
        if (root.manualScreen) {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] === root.manualScreen)
                    return root.manualScreen;
            }
        }
        const want = String(GreeterTheme.loginMonitor || "").trim().toLowerCase();
        if (want !== "") {
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && String(screens[i].name || "").toLowerCase() === want)
                    return screens[i];
            }
        }
        return screens[0];
    }

    Variants {
        model: Quickshell.screens

        delegate: GreeterScreen {
            required property var modelData
            targetScreen: modelData
            isPrimary: modelData === (root.activeScreen ?? modelData)
            onFocusRequested: root.manualScreen = modelData
        }
    }
}
