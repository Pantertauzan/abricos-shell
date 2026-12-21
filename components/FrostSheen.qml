import QtQuick
import "../services"

// Frosted top sheen shown when compositor blur is enabled.
Rectangle {
    property real strength: 1

    anchors.fill: parent
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    visible: Theme.frosted && strength > 0.001
    opacity: strength
    gradient: Gradient {
        GradientStop { position: 0.0; color: Theme.frostTint }
        GradientStop { position: 1.0; color: "transparent" }
    }
}
