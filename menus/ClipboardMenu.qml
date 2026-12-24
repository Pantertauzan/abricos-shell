import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "clipboard"

// RAM-only clipboard manager (text + images): search, filter All/Text/Images, ↑/↓/Enter or click
// to re-copy into Wayland clipboard, delete single entry or clear all. Wipes on reboot.
// Uses the same centered attached drawer style as StartMenu.
AttachedDrawer {
    id: root

    readonly property var filterIds: ["all", "text", "image"]
    property string query: ""
    property int filterIndex: 0
    property int selected: 0
    property bool confirmClear: false

    readonly property bool active: root.isOpen || root.visible
    readonly property var items: root.active ? ClipboardService.search(root.query, root.filterIds[root.filterIndex]) : []
    readonly property real maxListHeight: Math.round(340 * Theme.fontScale)

    function pick(i) {
        const entry = root.items[i];
        if (!entry)
            return;
        ClipboardService.copy(entry);
        root.close();
    }

    function move(delta) {
        const n = root.items.length;
        if (n > 0) {
            root.selected = (root.selected + delta + n) % n;
            list.positionViewAtIndex(root.selected, ListView.Contain);
        }
    }

    edge: "center"
    panelWidth: Math.round(520 * Theme.fontScale)
    showTopDivider: false
    bodyPad: Math.round(Theme.menuPadding * 0.9)

    onQueryChanged: root.selected = 0
    onFilterIndexChanged: root.selected = 0
    onItemsChanged: if (root.selected >= root.items.length) root.selected = Math.max(0, root.items.length - 1)
    onIsOpenChanged: {
        if (root.isOpen) {
            search.clear();
            root.selected = 0;
            root.confirmClear = false;
        } else {
            root.confirmClear = false;
            clearTimer.stop();
        }
    }
    onVisibleChanged: {
        if (root.visible)
            Qt.callLater(() => { if (root && search) search.focusInput(); });
    }

    Timer {
        running: root.isOpen
        interval: 60
        onTriggered: search.focusInput()
    }

    Timer {
        id: clearTimer
        interval: 3000
        onTriggered: root.confirmClear = false
    }

    // ── 1. Header bar (matching StartMenu sections) ─────────────
    SectionBar {
        title: "Clipboard"
        badge: ClipboardService.count + " in RAM · " + ClipboardService.formatBytes(ClipboardService.totalBytes)
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Theme.joinedGap

        // ── 2. Search & Filter Card ─────────────────────────────────
        MenuCard {
            groupPos: "top"
            spacing: Math.round(Theme.menuSpacing * 0.8)

            SearchField {
                id: search
                placeholder: "Search clipboard…"
                onTextChanged: root.query = text
                onMoveUp: root.move(-1)
                onMoveDown: root.move(1)
                onAccepted: root.pick(root.selected)
            }

            TabStrip {
                model: ["All", "Text", "Images"]
                currentIndex: root.filterIndex
                onSelected: index => root.filterIndex = index
            }
        }

        // ── 3. History Card ─────────────────────────────────────────
        MenuCard {
            groupPos: "bottom"
            spacing: Math.round(Theme.menuSpacing * 0.8)

            SectionHeader {
                text: root.query !== "" ? ("Matches · " + root.items.length) : "History"
            }

            ListView {
                id: list

                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, root.maxListHeight)
                visible: root.items.length > 0
                clip: true
                spacing: Math.round(Theme.menuSpacing * 0.5)
                boundsBehavior: Flickable.StopAtBounds
                model: root.items
                currentIndex: root.selected
                highlightFollowsCurrentItem: false

                delegate: ClipboardRow {
                    required property var modelData
                    required property int index

                    width: list.width
                    entry: modelData
                    selected: index === root.selected
                    active: root.active
                    onHovered: root.selected = index
                    onActivated: root.pick(index)
                    onRemoved: ClipboardService.remove(modelData)
                }
            }

            StyledText {
                visible: root.items.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                dim: true
                text: !ClipboardService.available ? "wl-clipboard not installed (install wl-clipboard)"
                    : ClipboardService.count === 0 ? "Clipboard is empty (RAM-only, wipes on reboot)"
                    : "No matching entries"
            }

            MenuButton {
                visible: ClipboardService.count > 0
                Layout.fillWidth: true
                icon: "close"
                danger: true
                highlighted: root.confirmClear
                horizontalAlignment: Qt.AlignHCenter
                text: root.confirmClear ? "Click again to clear all" : "Clear history"
                onClicked: {
                    if (root.confirmClear) {
                        root.confirmClear = false;
                        clearTimer.stop();
                        ClipboardService.clear();
                    } else {
                        root.confirmClear = true;
                        clearTimer.restart();
                    }
                }
            }
        }
    }
}
