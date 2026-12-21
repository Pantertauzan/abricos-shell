import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../launcher"

// Floating app search bar shown exclusively below StartMenu's main (home) page.
// Auto-focuses as soon as Start Menu opens so typing immediately filters installed apps;
// Up/Down picks a result, Enter launches & closes, Tab bubbles up to switch Start Menu tabs.
ColumnLayout {
    id: root

    property bool active: false
    property string query: ""
    property int selected: 0

    signal launchDone()

    readonly property bool hasQuery: root.query.trim() !== ""
    readonly property var results: (root.active && root.hasQuery) ? AppService.search(root.query, 24) : []
    readonly property real rowHeight: Math.round(Theme.menuRowHeight * 1.05)

    function focusInput() {
        if (root.active)
            field.focusInput();
    }

    function reset() {
        field.clear();
        root.query = "";
        root.selected = 0;
    }

    function launch(index) {
        const entry = root.results[index];
        if (!entry)
            return;
        AppService.launch(entry);
        root.reset();
        root.launchDone();
    }

    function move(delta) {
        const n = root.results.length;
        if (n > 0) {
            root.selected = (root.selected + delta + n) % n;
            list.positionViewAtIndex(root.selected, ListView.Contain);
        }
    }

    Layout.fillWidth: true
    spacing: Math.round(Theme.menuSpacing * 0.75)

    Component.onCompleted: {
        if (root.active) {
            Qt.callLater(() => { if (root) root.focusInput(); });
            focusRetry.restart();
        }
    }
    onQueryChanged: root.selected = 0
    onResultsChanged: if (root.selected >= root.results.length) root.selected = Math.max(0, root.results.length - 1)
    onActiveChanged: {
        if (root.active) {
            Qt.callLater(() => { if (root) root.focusInput(); });
            focusRetry.restart();
        } else {
            focusRetry.stop();
            root.reset();
        }
    }

    Timer {
        id: focusRetry
        interval: 60
        onTriggered: root.focusInput()
    }

    SearchField {
        id: field
        placeholder: "Search apps..."
        onTextChanged: root.query = text
        onMoveUp: root.move(-1)
        onMoveDown: root.move(1)
        onAccepted: root.launch(root.selected)
    }

    ListView {
        id: list

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(root.results.length, 4) * root.rowHeight
        visible: root.hasQuery && root.results.length > 0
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
        visible: root.hasQuery && root.results.length === 0
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        dim: true
        font.pixelSize: Theme.menuFontSizeSmall
        text: "No apps match \"" + root.query.trim() + "\""
    }
}
