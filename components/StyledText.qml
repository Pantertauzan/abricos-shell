import QtQuick
import "../services"

// Text on dark surfaces (islands, menus) with theme font defaults.
Text {
    property bool dim: false

    color: dim ? Theme.textDim : Theme.text
    font.family: Theme.fontFamily
    font.pixelSize: Theme.menuFontSize
    font.weight: Theme.fontWeight
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
