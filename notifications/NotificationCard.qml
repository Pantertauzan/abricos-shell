import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Attached notification card inside NotificationPopups drawer: badge-fill header + content card with actions and timeout bar.
Rectangle {
    id: card

    property var notification: null
    property string groupPos: ""
    property bool soleCard: false
    readonly property int timeout: NotificationService.timeoutMs(card.notification)
    readonly property string iconSource: NotificationService.iconSource(card.notification)
    readonly property bool critical: card.timeout === 0
    readonly property color headerFill: card.critical ? Theme.urgent : Theme.badgeFill
    readonly property color headerFg: card.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
    readonly property var buttons: Array.from(card.notification?.actions ?? [])
                                       .filter(a => a.identifier !== "default" && a.text !== "")
    readonly property bool _tl: card.groupPos !== "middle" && card.groupPos !== "bottom"
    readonly property bool _tr: card.groupPos !== "middle" && card.groupPos !== "bottom"
    readonly property bool _bl: card.groupPos !== "top" && card.groupPos !== "middle"
    readonly property bool _br: card.groupPos !== "top" && card.groupPos !== "middle"
    readonly property real innerRadius: Math.max(0, Theme.notifRadius - card.border.width)
    property real remaining: 1
    property bool _exiting: false
    property bool _closingByUser: false
    property real _remainingMs: 0
    property real _lastTick: 0

    signal closingStarted()

    function _resetTimer() {
        exitTimer.stop();
        card._exiting = false;
        card._closingByUser = false;
        card._remainingMs = card.timeout;
        card._lastTick = Date.now();
        card.remaining = 1;
    }

    function beginExit(dismissed) {
        if (card._exiting) return;
        card._exiting = true;
        card._closingByUser = !!dismissed;
        tickTimer.stop();
        if (card.soleCard && Theme.animEnabled && Theme.durDrawerClose > 0) {
            card.closingStarted();
            exitTimer.restart();
            return;
        }
        card._finishExit();
    }

    function _finishExit() {
        const n = card.notification;
        if (!n) return;
        if (card._closingByUser) NotificationService.dismiss(n);
        else NotificationService.expire(n);
    }

    function defaultAction() {
        const def = Array.from(card.notification?.actions ?? []).find(a => a.identifier === "default");
        if (def) def.invoke();
        else card.beginExit(true);
    }

    implicitHeight: Math.max(Theme.notifMinHeight, layout.implicitHeight + card.border.width * 2)
    topLeftRadius: card._tl ? Theme.notifRadius : 0
    topRightRadius: card._tr ? Theme.notifRadius : 0
    bottomLeftRadius: card._bl ? Theme.notifRadius : 0
    bottomRightRadius: card._br ? Theme.notifRadius : 0
    color: Theme.cardBg
    border.width: Math.max(1, Theme.thinBorderWidth)
    border.color: card.critical ? Theme.urgent : Theme.cardBorder
    Component.onCompleted: card._resetTimer()
    onNotificationChanged: if (card.notification) card._resetTimer()
    onTimeoutChanged: if (!card._exiting) { card._remainingMs = card.timeout; card._lastTick = Date.now(); card.remaining = 1; }

    HoverHandler { id: cardHover }

    Timer {
        id: tickTimer
        interval: 50
        repeat: true
        running: card.timeout > 0 && !card._exiting && card.notification !== null
        onTriggered: {
            const now = Date.now();
            const dt = Math.max(0, Math.min(250, now - card._lastTick));
            card._lastTick = now;
            if (cardHover.hovered || hover.containsMouse || closeMouse.containsMouse)
                return;
            card._remainingMs = Math.max(0, card._remainingMs - dt);
            card.remaining = card.timeout > 0 ? card._remainingMs / card.timeout : 0;
            if (card._remainingMs <= 0)
                card.beginExit(false);
        }
    }

    Timer {
        id: exitTimer
        interval: Math.max(40, Theme.durDrawerClose)
        onTriggered: card._finishExit()
    }

    MouseArea {
        id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: card.defaultAction()
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: card.border.width
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(Theme.menuRowHeight * 0.92)
            topLeftRadius: card._tl ? card.innerRadius : 0
            topRightRadius: card._tr ? card.innerRadius : 0
            bottomLeftRadius: 0; bottomRightRadius: 0
            color: card.headerFill

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(Theme.menuPadding * 0.65)
                anchors.rightMargin: Math.round(Theme.menuPadding * 0.5)
                spacing: Math.round(Theme.menuSpacing * 0.6)

                Item {
                    id: iconBox
                    implicitWidth: Math.round(Theme.menuIconSize * 1.15)
                    implicitHeight: implicitWidth

                    Image {
                        id: appImg
                        anchors.fill: parent
                        visible: ConfigService.options.notifShowIcons && card.iconSource !== "" && status === Image.Ready
                        source: ConfigService.options.notifShowIcons ? card.iconSource : ""
                        sourceSize: Qt.size(iconBox.implicitWidth * 2, iconBox.implicitHeight * 2)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true; cache: false
                    }
                    ThemedIcon {
                        anchors.centerIn: parent
                        visible: !appImg.visible
                        name: "bell"; size: Math.round(Theme.menuIconSize * 0.85); color: card.headerFg
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: card.notification?.appName || "Notification"
                    color: card.headerFg
                    elide: Text.ElideRight
                    font.weight: Font.Bold
                }

                Rectangle {
                    implicitWidth: Math.round(Theme.menuIconSize * 1.1)
                    implicitHeight: implicitWidth
                    radius: implicitHeight / 2
                    color: closeMouse.containsMouse ? Qt.alpha(card.headerFg, 0.18) : "transparent"

                    ThemedIcon {
                        anchors.centerIn: parent
                        name: "close"; size: Math.round(Theme.menuIconSize * 0.68); color: card.headerFg
                    }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: card.beginExit(true)
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitHeight: Math.max(Math.round(34 * Theme.fontScale), bodyCol.implicitHeight + Math.round(Theme.menuPadding * 1.25))

            ColumnLayout {
                id: bodyCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Math.round(Theme.menuPadding * 0.75)
                anchors.rightMargin: Math.round(Theme.menuPadding * 0.75)
                anchors.topMargin: Math.round(Theme.menuPadding * 0.55)
                spacing: 4

                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: card.notification?.summary ?? ""
                    font.weight: Font.Bold
                    wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: NotificationService.formatBody(card.notification?.body)
                    textFormat: Text.StyledText; dim: true
                    wrapMode: Text.WordWrap; maximumLineCount: 5; elide: Text.ElideRight
                    font.pixelSize: Theme.menuFontSizeSmall
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    visible: card.buttons.length > 0
                    spacing: 6

                    Repeater {
                        model: card.buttons
                        delegate: Rectangle {
                            required property var modelData
                            implicitWidth: label.implicitWidth + Theme.menuPadding
                            implicitHeight: Math.round(Theme.menuRowHeight * 0.8)
                            radius: Theme.badgeRadius
                            color: actionMouse.containsMouse ? Theme.badgeHover : Theme.badgeFill

                            StyledText {
                                id: label
                                anchors.centerIn: parent
                                text: modelData.text; color: Theme.badgeFg
                                font.weight: Font.Bold; font.pixelSize: Theme.menuFontSizeSmall
                            }
                            MouseArea {
                                id: actionMouse
                                anchors.fill: parent
                                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.invoke()
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        readonly property real inset: Math.max(Math.round(((card._bl || card._br) ? Theme.notifRadius : 0) * 0.75), 2)
        visible: card.timeout > 0
        anchors {
            left: parent.left; bottom: parent.bottom
            leftMargin: inset; bottomMargin: 2
        }
        width: Math.max(0, (parent.width - inset * 2) * card.remaining)
        height: 2; radius: 1
        color: card.headerFill; opacity: 0.75
    }
}
