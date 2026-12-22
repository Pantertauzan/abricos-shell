import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../services"
import "../components"
import "tray"

// Themed DBusMenu popup for a SystemTrayItem, rendered via QsMenuOpener inside AttachedDrawer.
// Supports arbitrary submenu drill-down with a Back header, without requiring QApplication.
AttachedDrawer {
    id: root

    property var trayItem: null
    property var stack: []                        // [{ title, handle }] for submenu drill-down

    readonly property var currentHandle: root.stack.length > 0
        ? root.stack[root.stack.length - 1].handle
        : (root.trayItem?.menu ?? null)
    readonly property string currentTitle: root.stack.length > 0
        ? root.stack[root.stack.length - 1].title
        : TrayService.labelFor(root.trayItem)
    readonly property string subtitle: root.stack.length === 0 ? TrayService.subtitleFor(root.trayItem) : ""
    readonly property var entries: opener.children ? (opener.children.values ?? []) : []
    readonly property real maxListHeight: Math.round(Theme.menuWidth * 1.3)

    edge: "anchor"
    showTopDivider: true
    bodyPad: Math.round(Theme.menuPadding * 0.9)
    panelWidth: Math.round(Theme.menuWidth * 0.96)

    function pushSubmenu(menuEntry) {
        if (!menuEntry)
            return;
        const next = root.stack.slice();
        next.push({ title: String(menuEntry.text ?? "Submenu"), handle: menuEntry });
        root.stack = next;
    }

    function popSubmenu() {
        if (root.stack.length === 0)
            return;
        root.stack = root.stack.slice(0, root.stack.length - 1);
    }

    Component.onCompleted: if (root.isOpen) loadGrace.restart()
    onTrayItemChanged: root.stack = []
    onIsOpenChanged: if (root.isOpen) loadGrace.restart()
    onClosed: root.stack = []
    onCurrentHandleChanged: {
        listView.contentY = 0;
        if (root.isOpen) loadGrace.restart();
    }

    QsMenuOpener {
        id: opener
        menu: (root.isOpen || root.visible) ? root.currentHandle : null
    }

    Timer {
        id: loadGrace
        interval: 250
    }

    // ── 1. Top App / Submenu Banner (Badge fill) ────────────────
    MenuBanner {
        icon: root.stack.length > 0 ? "chevron-left" : "apps"
        title: root.currentTitle
        uppercase: false
        subtitle: root.stack.length > 0 ? TrayService.labelFor(root.trayItem)
                : (root.subtitle || "System tray")
        customLeading: root.stack.length === 0 && headerIcon.visible

        leading: IconImage {
            id: headerIcon
            anchors.centerIn: parent
            visible: root.stack.length === 0 && root.trayItem !== null
                     && String(root.trayItem.icon ?? "") !== "" && status !== Image.Error
            implicitSize: Math.round(22 * Theme.fontScale)
            source: root.trayItem ? String(root.trayItem.icon ?? "") : ""
            mipmap: true
            asynchronous: true
            Component.onCompleted: if (headerIcon.backer) headerIcon.backer.cache = false
        }
    }

    // ── 2. Actions Card (scrollable for long app menus) ─────────
    MenuCard {
        spacing: Math.round(Theme.menuSpacing * 0.7)

        MenuButton {
            visible: root.stack.length > 0
            Layout.fillWidth: true
            icon: "chevron-left"
            text: "Back"
            onClicked: root.popSubmenu()
        }

        SectionHeader {
            text: root.stack.length > 0 ? "Submenu" : "Actions"
        }

        Flickable {
            id: listView
            visible: root.entries.length > 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(itemsCol.implicitHeight, root.maxListHeight)
            contentWidth: width
            contentHeight: itemsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, Math.max(0, contentHeight - height)))

            ColumnLayout {
                id: itemsCol
                width: listView.width
                spacing: Math.max(3, Math.round(Theme.menuSpacing * 0.55))

                Repeater {
                    model: opener.children

                    delegate: TrayMenuRow {
                        required property var modelData
                        entry: modelData
                        onActivated: root.close()
                        onOpenSubmenu: menuEntry => root.pushSubmenu(menuEntry)
                    }
                }
            }
        }

        StyledText {
            visible: root.entries.length === 0
            dim: true
            text: loadGrace.running ? "Loading menu…" : "No menu actions"
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.bottomMargin: 4
        }
    }
}
