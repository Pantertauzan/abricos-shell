import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Attached notification card inside NotificationPopups drawer: single solid-color card with rounded icon, title/body, actions, and timeout bar.
Rectangle {
    id: card

    property var notification: null
    property string groupPos: ""
    property bool soleCard: false
    readonly property int timeout: NotificationService.timeoutMs(card.notification)
    readonly property string iconSource: NotificationService.iconSource(card.notification, true)
    readonly property string fallbackIconSource: NotificationService.appIconSource(card.notification)
    readonly property bool hasDistinctAppBadge: card.iconSource !== "" && card.fallbackIconSource !== ""
                                             && card.iconSource !== card.fallbackIconSource
    readonly property bool critical: card.timeout === 0
    readonly property color cardFill: card.critical ? Theme.urgent : Theme.badgeFill
    readonly property color fg: card.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
    readonly property real pad: Math.round(Theme.menuPadding * 0.75)
    readonly property string titleText: card.notification?.summary || card.notification?.appName || "Notification"
    readonly property string bodyText: {
        const rawBody = NotificationService.formatBody(card.notification?.body);
        if (rawBody !== "")
            return rawBody;
        const app = String(card.notification?.appName ?? "");
        const sum = String(card.notification?.summary ?? "");
        return (app !== "" && sum !== "" && app !== sum) ? NotificationService.formatBody(app) : "";
    }
    readonly property var buttons: Array.from(card.notification?.actions ?? [])
                                       .filter(a => a.identifier !== "default" && a.text !== "")
    readonly property bool _tl: !Theme.squareJoinedCorners || (card.groupPos !== "middle" && card.groupPos !== "bottom")
    readonly property bool _tr: !Theme.squareJoinedCorners || (card.groupPos !== "middle" && card.groupPos !== "bottom")
    readonly property bool _bl: !Theme.squareJoinedCorners || (card.groupPos !== "top" && card.groupPos !== "middle")
    readonly property bool _br: !Theme.squareJoinedCorners || (card.groupPos !== "top" && card.groupPos !== "middle")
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
        NotificationService.openNotificationApp(card.notification);
        card.beginExit(true);
    }

    implicitHeight: Math.max(Theme.notifMinHeight, layout.implicitHeight + card.pad * 2)
    topLeftRadius: card._tl ? Theme.notifRadius : 0
    topRightRadius: card._tr ? Theme.notifRadius : 0
    bottomLeftRadius: card._bl ? Theme.notifRadius : 0
    bottomRightRadius: card._br ? Theme.notifRadius : 0
    color: card.cardFill
    border.width: Math.max(1, Theme.thinBorderWidth)
    border.color: Qt.alpha(card.fg, 0.22)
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

    RowLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: Math.round(Theme.menuSpacing * 0.85)

        Item {
            id: iconSlot
            visible: ConfigService.options.notifShowIcons
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: Math.round(36 * Theme.fontScale)
            implicitHeight: implicitWidth

            Rectangle {
                id: iconBox
                anchors.fill: parent
                radius: Math.max(6, Math.round(Theme.badgeRadius * 0.7))
                color: Qt.alpha(card.fg, 0.14)
                clip: true

                Image {
                    id: appImg
                    anchors.fill: parent
                    anchors.margins: Math.round(3 * Theme.fontScale)
                    visible: ConfigService.options.notifShowIcons && card.iconSource !== "" && status === Image.Ready
                    source: ConfigService.options.notifShowIcons ? card.iconSource : ""
                    sourceSize: Qt.size(iconSlot.implicitWidth * 2, iconSlot.implicitHeight * 2)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                    cache: false
                }
                Image {
                    id: fallbackImg
                    anchors.fill: parent
                    anchors.margins: Math.round(3 * Theme.fontScale)
                    visible: !appImg.visible && ConfigService.options.notifShowIcons
                             && card.fallbackIconSource !== "" && status === Image.Ready
                    source: (!appImg.visible && ConfigService.options.notifShowIcons
                             && card.fallbackIconSource !== card.iconSource) ? card.fallbackIconSource : ""
                    sourceSize: Qt.size(iconSlot.implicitWidth * 2, iconSlot.implicitHeight * 2)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                }
                ThemedIcon {
                    anchors.centerIn: parent
                    visible: !appImg.visible && !fallbackImg.visible
                    name: "bell"
                    size: Math.round(Theme.menuIconSize * 1.05)
                    color: card.fg
                }
            }

            // Small corner app icon badge when the primary image is a message avatar/thumbnail.
            Rectangle {
                visible: appImg.visible && card.hasDistinctAppBadge && badgeImg.status === Image.Ready
                width: Math.round(16 * Theme.fontScale)
                height: width
                radius: Math.round(width * 0.35)
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: -Math.round(3 * Theme.fontScale)
                anchors.bottomMargin: -Math.round(3 * Theme.fontScale)
                color: card.cardFill
                border.width: 1
                border.color: Qt.alpha(card.fg, 0.25)

                Image {
                    id: badgeImg
                    anchors.fill: parent
                    anchors.margins: 2
                    source: (ConfigService.options.notifShowIcons && card.hasDistinctAppBadge) ? card.fallbackIconSource : ""
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    asynchronous: true
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Math.round(3 * Theme.fontScale)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(Theme.menuSpacing * 0.5)

                StyledText {
                    Layout.fillWidth: true
                    text: card.titleText
                    color: card.fg
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }

                StyledText {
                    text: "now"
                    color: Qt.alpha(card.fg, 0.68)
                    font.pixelSize: Theme.menuFontSizeSmall
                }

                Rectangle {
                    implicitWidth: Math.round(Theme.menuIconSize * 1.1)
                    implicitHeight: implicitWidth
                    radius: implicitHeight / 2
                    color: closeMouse.containsMouse ? Qt.alpha(card.fg, 0.16) : "transparent"

                    ThemedIcon {
                        anchors.centerIn: parent
                        name: "close"
                        size: Math.round(Theme.menuIconSize * 0.68)
                        color: card.fg
                    }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: card.beginExit(true)
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.bodyText
                textFormat: Text.StyledText
                color: Qt.alpha(card.fg, 0.86)
                wrapMode: Text.WordWrap
                maximumLineCount: 4
                elide: Text.ElideRight
                font.pixelSize: Theme.menuFontSizeSmall
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(4 * Theme.fontScale)
                visible: card.buttons.length > 0
                spacing: Math.round(6 * Theme.fontScale)

                Repeater {
                    model: card.buttons
                    delegate: Rectangle {
                        required property var modelData
                        implicitWidth: label.implicitWidth + Theme.menuPadding
                        implicitHeight: Math.round(Theme.menuRowHeight * 0.78)
                        radius: Theme.badgeRadius
                        color: actionMouse.containsMouse ? Qt.alpha(card.fg, 0.28) : Qt.alpha(card.fg, 0.16)

                        StyledText {
                            id: label
                            anchors.centerIn: parent
                            text: modelData.text
                            color: card.fg
                            font.weight: Font.Bold
                            font.pixelSize: Theme.menuFontSizeSmall
                        }
                        MouseArea {
                            id: actionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: modelData.invoke()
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
            left: parent.left
            bottom: parent.bottom
            leftMargin: inset
            bottomMargin: 2
        }
        width: Math.max(0, (parent.width - inset * 2) * card.remaining)
        height: 2
        radius: 1
        color: Qt.alpha(card.fg, 0.42)
    }
}
