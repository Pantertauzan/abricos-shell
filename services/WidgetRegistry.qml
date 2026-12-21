pragma Singleton

import QtQuick
import Quickshell

// Registry of desktop / background widget types (relative to widgets/).
// Adding a future background widget = create widgets/<Name>Widget.qml + add one entry here.
// Every widget component receives: widgetData (object), screenName (string),
// widgetScale (real), and editing (bool).
Singleton {
    id: root

    readonly property var widgets: ({
        "clock": {
            label: "Clock",
            description: "Login-screen style time and date display.",
            file: "ClockWidget.qml",
            defaultX: 0.5,
            defaultY: 0.14,
            defaultScale: 1.0,
            minScale: 0.6,
            maxScale: 2.0,
            interactive: false,
            frosted: false
        },
        "spotify": {
            label: "Spotify",
            description: "Now playing card, playback controls, and tall Cava visualizer.",
            file: "SpotifyWidget.qml",
            defaultX: 0.96,
            defaultY: 0.85,
            defaultScale: 1.0,
            minScale: 0.7,
            maxScale: 1.5,
            interactive: true,
            frosted: true
        },
        "monitor": {
            label: "System Monitor",
            description: "Live CPU, RAM, and GPU usage with temperatures.",
            file: "MonitorWidget.qml",
            defaultX: 0.04,
            defaultY: 0.85,
            defaultScale: 1.0,
            minScale: 0.7,
            maxScale: 1.6,
            interactive: false,
            frosted: true
        }
    })

    readonly property var types: Object.keys(widgets)

    function has(type) {
        return type !== "" && Object.prototype.hasOwnProperty.call(widgets, type);
    }

    function meta(type) {
        return has(type) ? widgets[type] : null;
    }

    function widgetUrl(type) {
        const entry = meta(type);
        if (!entry || !entry.file) {
            console.warn("[WidgetRegistry] unknown widget type:", type);
            return "";
        }
        return Qt.resolvedUrl("../widgets/" + entry.file);
    }
}
