import QtQuick
import Quickshell

// Hosts one DockWindow per connected monitor (unloaded by shell.qml when off or empty).
Scope {
    Variants {
        model: Quickshell.screens

        delegate: DockWindow {
            required property var modelData
            targetScreen: modelData
        }
    }
}
