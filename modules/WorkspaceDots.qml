import QtQuick
import "../services"
import "tags"

// Recessed capsule pill displaying MangoWM workspace dots with animated active-dot glide & wheel scrolling.
Rectangle {
    id: root

    property string screenName: ""
    readonly property var tags: {
        void MangoService.tagsRev;
        void MangoService.available;
        return MangoService.tagsForMonitor(root.screenName) ?? [];
    }
    readonly property int tagTotal: root.tags.length
    readonly property int activeIndex: root.tags.findIndex(t => t?.active)
    readonly property real slotSize: Math.max(10, Math.round(Theme.badgeHeight * 0.52))
    readonly property real stepWidth: root.slotSize + Math.max(3, Math.round(Theme.badgeSpacing * 0.85))
    readonly property real hPad: Math.max(5, Math.round(Theme.badgePadding * 0.9))

    property real wheelAccumulator: 0
    property real ballPos: 0
    property bool _ballReady: false

    function switchTo(tag) {
        if (!tag?.exists) return;
        if (tag.active) PopupService.toggle(PopupService.makeId("start", root.screenName));
        else MangoService.switchTag(root.screenName, tag.index);
    }

    function cycle(direction) {
        const list = root.tags, n = list.length;
        if (n === 0) return;
        let current = root.activeIndex;
        if (current < 0) current = direction > 0 ? -1 : n;
        for (let step = 1; step <= n; step++) {
            const i = (((current + direction * step) % n) + n) % n;
            if (i === current) return;
            if (list[i]?.exists) { root.switchTo(list[i]); return; }
        }
    }

    function handleWheel(event) {
        root.wheelAccumulator += event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
        if (Math.abs(root.wheelAccumulator) < 120) return;
        const dir = root.wheelAccumulator > 0 ? -1 : 1;
        root.wheelAccumulator %= 120;
        root.cycle(dir);
    }

    implicitWidth: dotRow.implicitWidth + hPad * 2
    implicitHeight: Theme.badgeHeight
    radius: Theme.barItemRadius
    color: Theme.floatingBar ? "transparent" : Theme.barPillBg
    border.width: Theme.floatingBar ? 0 : 1
    border.color: Theme.border

    onActiveIndexChanged: {
        if (root.activeIndex < 0) { ballAnim.stop(); return; }
        if (!root._ballReady || !Theme.animEnabled) {
            ballAnim.stop();
            root.ballPos = root.activeIndex;
            root._ballReady = true;
            return;
        }
        ballAnim.to = root.activeIndex;
        ballAnim.restart();
    }

    Component.onCompleted: {
        if (root.activeIndex >= 0) {
            root.ballPos = root.activeIndex;
            root._ballReady = true;
        }
    }

    NumberAnimation {
        id: ballAnim; target: root; property: "ballPos"
        duration: Theme.durNormal; easing.type: Theme.easing
    }

    Item {
        anchors.centerIn: parent
        width: dotRow.implicitWidth
        height: Theme.badgeHeight

        Row {
            id: dotRow
            spacing: Math.max(3, Math.round(Theme.badgeSpacing * 0.85))
            height: parent.height

            Repeater {
                model: root.tagTotal

                delegate: TagDot {
                    id: tile
                    required property int index
                    tag: root.tags[tile.index] ?? null
                    slotSize: root.slotSize
                    isPrimaryActive: tile.index === root.activeIndex
                    ballProximity: root._ballReady && root.activeIndex >= 0
                                   ? Math.max(0, 1 - Math.abs(root.ballPos - tile.index)) : 0
                    onActivated: root.switchTo(tile.tag)
                }
            }
        }

        Rectangle {
            readonly property real dSize: Math.max(7, Math.round(root.slotSize * 0.92))
            z: 2
            visible: root._ballReady && root.activeIndex >= 0 && root.tagTotal > 0
            width: dSize
            height: dSize
            x: root.ballPos * root.stepWidth + (root.slotSize - width) / 2
            y: (parent.height - height) / 2
            radius: Math.min(width, height) / 2 * Theme.tagRoundness
            color: Theme.workspaceActive
        }
    }

    WheelHandler {
        target: null
        onWheel: event => root.handleWheel(event)
    }
}
