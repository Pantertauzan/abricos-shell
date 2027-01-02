import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../services"
import "../../components"

// Theme + Desktop Widgets tab in StartMenu:
//   [ Theme ] bar -> 2-column theme & wallpaper cards -> [ Widgets ] bar -> widget controls.
ColumnLayout {
    id: root

    property bool active: true
    readonly property int cardImgH: Math.round(112 * Theme.fontScale)
    readonly property int cardHdrH: Math.round(30 * Theme.fontScale)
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

            MenuBanner {
                compact: true
                icon: "paintbrush"
                title: "Theme"
                subtitle: "Active · " + ConfigService.options.themePreset
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: Theme.menuSpacing
                rowSpacing: Theme.menuSpacing

                Repeater {
                    model: ThemePresets.names

                    delegate: ClippingRectangle {
                        id: tile

                        required property string modelData
                        readonly property bool selected: ConfigService.options.themePreset === modelData
                        readonly property var preset: {
                            void ThemePresets.version;
                            return ThemePresets.presets[modelData] ?? ({});
                        }
                        readonly property string wallUrl: {
                            void ThemePresets.version;
                            return root.active ? ThemePresets.wallpaperUrl(modelData) : "";
                        }

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: root.cardHdrH + root.cardImgH
                        radius: Math.max(8, Theme.menuRadius)
                        color: Theme.cardBg
                        border.width: selected ? 2 : Math.max(1, Theme.thinBorderWidth)
                        border.color: selected ? Theme.badgeFill : tileArea.containsMouse ? Theme.textDim : Theme.cardBorder
                        scale: tileArea.pressed ? 0.98 : 1.0
                        Behavior on border.color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }
                        Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durFast; easing.type: Theme.easing } }

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: root.cardHdrH
                                color: tile.selected ? Theme.badgeFill : tileArea.containsMouse ? Theme.surfaceHover : Theme.surface
                                Behavior on color { enabled: Theme.animEnabled; ColorAnimation { duration: Theme.durFast } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: Math.round(Theme.menuPadding * 0.75)
                                    anchors.rightMargin: Math.round(Theme.menuPadding * 0.65)
                                    spacing: 6

                                    StyledText {
                                        Layout.fillWidth: true; text: tile.modelData; font.weight: Font.Bold
                                        color: tile.selected ? Theme.badgeFg : Theme.text; elide: Text.ElideRight
                                    }
                                    ThemedIcon {
                                        visible: tile.selected; name: "check"
                                        size: Math.round(Theme.menuIconSize * 0.8); color: Theme.badgeFg
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: tile.selected ? Theme.badgeFill : Theme.border }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                RowLayout {
                                    anchors.fill: parent; visible: wallImg.status !== Image.Ready; spacing: 0
                                    Repeater {
                                        model: [tile.preset.colorIslandBg, tile.preset.colorCardBg,
                                                tile.preset.colorBadgeFill, tile.preset.colorAccent]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true; Layout.fillHeight: true; color: modelData ?? Theme.surface
                                        }
                                    }
                                }

                                Image {
                                    id: wallImg
                                    anchors.fill: parent
                                    visible: tile.wallUrl !== "" && status === Image.Ready
                                    source: tile.wallUrl; sourceSize.width: 360; cache: true
                                    fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true
                                    scale: tileArea.containsMouse ? 1.05 : 1.0
                                    Behavior on scale { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
                                }
                            }
                        }

                        MouseArea {
                            id: tileArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperService.applyTheme(tile.modelData)
                        }
                    }
                }
            }

            StyledText {
                visible: WallpaperService.lastError !== ""; Layout.fillWidth: true
                text: WallpaperService.lastError; color: Theme.urgent
                font.pixelSize: Theme.menuFontSizeSmall; wrapMode: Text.WordWrap
            }

            MenuBanner {
                compact: true
                icon: "dashboard"
                title: "Widgets"
                subtitle: !WidgetService.enabled ? "Disabled"
                        : WidgetService.locked ? "Locked · click-through"
                        : "Unlocked · drag to move"
            }

            StartWidgetsSection {}
        }
    }
}
