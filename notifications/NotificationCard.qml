import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"

// Floating notification card: badge-fill header + content card with actions and timeout bar.
Rectangle {
    id: card

    property var notification: null
    readonly property int timeout: NotificationService.timeoutMs(card.notification)
    readonly property string iconSource: NotificationService.iconSource(card.notification)
    readonly property bool critical: card.timeout === 0
    readonly property color headerFill: card.critical ? Theme.urgent : Theme.badgeFill
    readonly property color headerFg: card.critical ? Theme.contrastOn(Theme.urgent) : Theme.badgeFg
    readonly property var buttons: Array.from(card.notification?.actions ?? [])
                                       .filter(a => a.identifier !== "default" && a.text !== "")
    readonly property real pad: Math.round(Theme.menuPadding * 0.65)
    readonly property real innerRadius: Math.max(0, Math.min(Theme.badgeRadius, card.radius - 2))
    property real remaining: 1
    property real enterProgress: 0

    function defaultAction() {
        const def = Array.from(card.notification?.actions ?? []).find(a => a.identifier === "default");
        if (def) def.invoke();
        else NotificationService.dismiss(card.notification);
    }

    implicitHeight: Math.max(Theme.notifMinHeight, layout.implicitHeight + card.pad * 2)
    radius: Theme.notifRadius
    color: Theme.menuBg
    border.width: Math.max(1, Theme.thinBorderWidth)
    border.color: card.critical ? Theme.urgent : Theme.menuBorder
    opacity: enterProgress
    scale: 0.96 + 0.04 * enterProgress
    layer.enabled: enterProgress > 0 && enterProgress < 1
    transform: Translate { y: (1 - card.enterProgress) * -8 }
    Component.onCompleted: card.enterProgress = 1

    Behavior on enterProgress { enabled: Theme.animEnabled; NumberAnimation { duration: Theme.durNormal; easing.type: Theme.easing } }
    FrostSheen { strength: Theme.menuFrostStrength }

    HoverHandler { id: cardHover }

    NumberAnimation {
        id: countdown
        target: card; property: "remaining"; from: 1; to: 0
        running: card.timeout > 0
        paused: running && (cardHover.hovered || hover.containsMouse || closeMouse.containsMouse)
        duration: Math.max(1, card.timeout)
        onFinished: NotificationService.expire(card.notification)
    }

    MouseArea {
        id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        onClicked: card.defaultAction()
    }

    ColumnLayout {
        id: layout
        anchors.fill: parent
        anchors.margins: card.pad
        spacing: Math.max(2, Theme.thinBorderWidth)

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.round(Theme.menuRowHeight * 0.92)
            topLeftRadius: card.innerRadius; topRightRadius: card.innerRadius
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
                        onClicked: NotificationService.dismiss(card.notification)
                    }
                }
            }
        }

        MenuCard {
            Layout.fillHeight: true
            Layout.minimumHeight: Math.round(34 * Theme.fontScale)
            pad: Math.round(Theme.menuPadding * 0.75)
            spacing: 4
            topLeftRadius: 0; topRightRadius: 0
            bottomLeftRadius: card.innerRadius; bottomRightRadius: card.innerRadius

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

    Rectangle {
        readonly property real inset: Math.max(Math.round(card.radius * 0.75), 8)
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
