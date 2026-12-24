import QtQuick
import "../services"
import "taskbar"

// Frameless Windows-style centered top-bar taskbar strip (app icons directly on the bar, no box).
Row {
    id: root

    property string screenName: ""

    spacing: Math.round(6 * Theme.scale)

    Repeater {
        model: DockService.taskbarItems

        delegate: TaskbarItem {}
    }
}
