import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"

// Start Menu Dock page: placement mode (Hidden / In Bar / Own Island), island visibility/size, pinned strip, and app search.
ColumnLayout {
    id: root

    property bool active: true
    property string query: ""
    property int selected: 0
    property string _lastIslandMode: "start"

    readonly property var placementIds: ["off", "bar", "island"]
    readonly property var placementLabels: ["Hidden", "In Bar", "Own Island"]
    readonly property string placementKey: DockService.isIsland ? "island" : DockService.mode
    readonly property var islandIds: ["start", "always"]
    readonly property var islandLabels: ["Smart", "Always"]
    readonly property string modeBadge: DockService.mode === "off" ? "Hidden"
                                      : DockService.mode === "bar" ? "In Bar"
                                      : DockService.mode === "always" ? "Always" : "Smart"
    readonly property var searchResults: root.active ? AppService.search(root.query, 60) : []
    readonly property int rowH: Math.round(38 * Theme.fontScale)

    function move(delta) {
        const n = root.searchResults.length;
        if (n <= 0) return;
        root.selected = (root.selected + delta + n) % n;
        appList.positionViewAtIndex(root.selected, ListView.Contain);
    }

    spacing: Theme.menuSpacing
    Component.onCompleted: if (DockService.isIsland) root._lastIslandMode = DockService.mode
    onQueryChanged: root.selected = 0
    onSearchResultsChanged: if (root.selected >= root.searchResults.length) root.selected = Math.max(0, root.searchResults.length - 1)

    Connections {
        target: DockService
        function onModeChanged() {
            if (DockService.isIsland)
                root._lastIslandMode = DockService.mode;
        }
    }

    MenuBanner {
        compact: true
        icon: "dock"
        title: "App Dock"
        subtitle: root.modeBadge + " · " + DockService.entries.length + " pinned"
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: Theme.joinedGap

        MenuCard {
            groupPos: "top"
            RowLayout {
                Layout.fillWidth: true
                StyledText { text: "Dock visibility"; Layout.fillWidth: true }
                StyledText {
                    dim: true; font.pixelSize: Theme.menuFontSizeSmall
                    text: DockService.mode === "off" ? "Always hidden"
                        : DockService.mode === "bar" ? "Centered icons inside bar"
                        : DockService.mode === "always" ? "Separate island, always visible"
                        : "Separate island (empty desktop / Start Menu)"
                }
            }

            TabStrip {
                model: root.placementLabels
                currentIndex: Math.max(0, root.placementIds.indexOf(root.placementKey))
                onSelected: idx => {
                    const id = root.placementIds[idx];
                    DockService.setMode(id === "island" ? (root._lastIslandMode === "always" ? "always" : "start") : id);
                }
            }

            RowLayout {
                visible: DockService.isIsland
                Layout.fillWidth: true
                StyledText { text: "Island visibility"; Layout.fillWidth: true }
                StyledText {
                    dim: true; font.pixelSize: Theme.menuFontSizeSmall
                    text: DockService.mode === "always" ? "Always visible" : "Empty desktop / Start Menu"
                }
            }

            TabStrip {
                visible: DockService.isIsland
                model: root.islandLabels
                currentIndex: Math.max(0, root.islandIds.indexOf(DockService.mode))
                onSelected: idx => {
                    const next = root.islandIds[idx];
                    root._lastIslandMode = next;
                    DockService.setMode(next);
                }
            }

            SliderRow {
                visible: DockService.isIsland
                label: "Icon size"
                from: 36; to: 64; stepSize: 2
                formatter: v => Math.round(v) + " px"
                value: DockService.iconSize
                onMoved: v => DockService.setIconSize(v)
            }
        }

        DockPinnedStrip { groupPos: "middle" }

        MenuCard {
            groupPos: "bottom"
            Layout.fillHeight: true
            SearchField {
                placeholder: "Search programs to pin or unpin…"
                onTextChanged: root.query = text
                onMoveUp: root.move(-1)
                onMoveDown: root.move(1)
                onAccepted: {
                    const entry = root.searchResults[root.selected];
                    if (entry) DockService.toggleApp(entry);
                }
            }

            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Math.round(76 * Theme.fontScale)
                visible: root.searchResults.length > 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.searchResults

                delegate: Rectangle {
                    id: appRow
                    required property var modelData
                    required property int index
                    readonly property bool pinned: DockService.isPinned(modelData)
                    readonly property string ico: AppService.iconSource(modelData)

                    width: appList.width; height: root.rowH
                    radius: Math.max(6, Theme.badgeRadius - 2)
                    color: rowArea.containsMouse || appRow.index === root.selected ? Theme.surfaceHover : "transparent"

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Math.round(8 * Theme.fontScale)
                        anchors.rightMargin: Math.round(8 * Theme.fontScale)
                        spacing: Math.round(8 * Theme.fontScale)

                        Item {
                            id: rowIconBox
                            implicitWidth: Math.round(22 * Theme.fontScale); implicitHeight: implicitWidth
                            Image {
                                id: rowImg; anchors.fill: parent
                                visible: appRow.ico !== "" && status === Image.Ready
                                source: appRow.ico; sourceSize: Qt.size(rowIconBox.implicitWidth * 2, rowIconBox.implicitHeight * 2)
                                fillMode: Image.PreserveAspectFit; asynchronous: true; cache: false; smooth: true
                            }
                            ThemedIcon { anchors.centerIn: parent; visible: !rowImg.visible; name: "apps"; size: Math.round(16 * Theme.fontScale); color: Theme.textDim }
                        }

                        StyledText { Layout.fillWidth: true; text: appRow.modelData?.name ?? ""; elide: Text.ElideRight }

                        Rectangle {
                            implicitWidth: pinLbl.implicitWidth + Math.round(14 * Theme.fontScale)
                            implicitHeight: Math.round(22 * Theme.fontScale)
                            radius: Math.max(6, Theme.badgeRadius - 3)
                            color: appRow.pinned ? Theme.badgeFill : Theme.surface
                            StyledText {
                                id: pinLbl; anchors.centerIn: parent
                                text: appRow.pinned ? "Pinned" : "+ Pin"
                                font.pixelSize: Theme.menuFontSizeSmall
                                font.weight: appRow.pinned ? Font.Bold : Font.Medium
                                color: appRow.pinned ? Theme.badgeFg : Theme.textDim
                            }
                        }
                    }

                    MouseArea {
                        id: rowArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onPositionChanged: root.selected = appRow.index
                        onClicked: DockService.toggleApp(appRow.modelData)
                    }
                }
            }

            Item {
                visible: root.searchResults.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: Math.round(76 * Theme.fontScale)

                StyledText {
                    anchors.centerIn: parent
                    dim: true
                    text: "No matching programs"
                }
            }
        }
    }
}
