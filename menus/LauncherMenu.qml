import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import "launcher"

// App launcher: type to filter, ↑/↓ to pick, Enter (or click) to launch, Escape to close.
CenterOverlay {
    id: root

    property string query: ""
    property int selected: 0
    readonly property var results: (root.isOpen || root.visible) ? AppService.search(root.query, 60) : []
    readonly property int visibleRows: 7
    readonly property real rowHeight: Math.round(Theme.menuRowHeight * 1.15)

    function launch(i) {
        const entry = root.results[i];
        if (!entry)
            return;
        AppService.launch(entry);
        root.close();
    }

    function move(delta) {
        const n = root.results.length;
        if (n > 0) {
            root.selected = (root.selected + delta + n) % n;
            list.positionViewAtIndex(root.selected, ListView.Contain);
        }
    }

    panelWidth: Math.round(460 * Theme.fontScale)
    centered: true                  // middle of the screen, background dimmed
    dim: true

    onQueryChanged: root.selected = 0
    onResultsChanged: if (root.selected >= root.results.length) root.selected = Math.max(0, root.results.length - 1)
    onIsOpenChanged: {
        if (root.isOpen) {
            field.clear();
            root.selected = 0;
        }
    }
    // CenterOverlay focuses its panel when it opens; hand the focus to the search field.
    onVisibleChanged: {
        if (root.visible)
            Qt.callLater(() => { if (root && field) field.focusInput(); });
    }
    Component.onDestruction: AppService.releaseCache()

    Timer {
        // Second attempt once the surface has its keyboard focus (first open after start).
        running: root.isOpen
        interval: 60
        onTriggered: field.focusInput()
    }

    // ── 1. Top Applications Banner (Badge fill) ─────────────────
    MenuBanner {
        icon: "apps"
        title: "Applications"
        subtitle: root.query !== ""
            ? (root.results.length + " matching · " + AppService.apps.length + " installed")
            : (AppService.apps.length + " installed · ↑/↓ Enter")
    }

    // ── 2. Search & Results Card ────────────────────────────────
    MenuCard {
        spacing: Math.round(Theme.menuSpacing * 0.85)

        SearchField {
            id: field
            placeholder: "Search apps…"
            onTextChanged: root.query = text
            onMoveUp: root.move(-1)
            onMoveDown: root.move(1)
            onAccepted: root.launch(root.selected)
        }

        SectionHeader {
            visible: root.results.length > 0
            text: root.query !== "" ? "Matches" : "Apps"
        }

        ListView {
            id: list

            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(root.results.length, root.visibleRows) * root.rowHeight
            visible: root.results.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.results
            currentIndex: root.selected
            highlightFollowsCurrentItem: false

            delegate: AppRow {
                required property var modelData
                required property int index

                width: list.width
                implicitHeight: root.rowHeight
                entry: modelData
                selected: index === root.selected
                onHovered: root.selected = index
                onActivated: root.launch(index)
            }
        }

        StyledText {
            visible: root.results.length === 0
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: AppService.apps.length === 0 ? "No applications found" : "No apps match \"" + root.query + "\""
            dim: true
        }
    }
}
