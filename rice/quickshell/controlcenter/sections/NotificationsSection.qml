import QtQuick
import Quickshell.Services.Notifications
import "../components"

Card {
    id: section

    property var server: null
    property bool dnd: false
    property bool active: false
    property int revision: 0

    signal dndRequested(bool value)

    icon: "󰂚"
    title: "Notifications"
    accent: Theme.cyan

    readonly property var items: {
        section.revision;
        if (!section.server)
            return [];
        const list = section.server.trackedNotifications.values.slice();
        list.reverse();
        return list.slice(0, 4);
    }

    readonly property int count: {
        section.revision;
        return section.server ? section.server.trackedNotifications.values.length : 0;
    }

    function dismiss(item) {
        if (!item)
            return;
        item.tracked = false;
        item.dismiss();
    }

    function clearAll() {
        if (!section.server)
            return;
        const list = section.server.trackedNotifications.values.slice();
        for (let i = 0; i < list.length; i++) {
            list[i].tracked = false;
            list[i].dismiss();
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: section.active
        onTriggered: section.revision++
    }

    headerRight: Row {
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: section.count > 0 ? "Clear" : ""
            color: clearMouse.containsMouse ? Theme.white : Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 11

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: section.clearAll()
            }
        }

        Row {
            spacing: 7

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "DND"
                color: section.dnd ? Theme.cyan : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            ToggleSwitch {
                checked: section.dnd
                onToggled: value => section.dndRequested(value)
            }
        }
    }

    Text {
        width: parent.width
        visible: section.count === 0
        text: "No notifications"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    Repeater {
        model: section.items

        delegate: Rectangle {
            id: item

            required property var modelData

            width: parent.width
            implicitHeight: itemColumn.implicitHeight + 18
            radius: 8
            color: hover.hovered ? Theme.hover : Theme.input
            border.width: 1
            border.color: item.modelData.urgency === NotificationUrgency.Critical
                ? Theme.red
                : "transparent"

            HoverHandler {
                id: hover
            }

            Rectangle {
                width: 3
                radius: 2
                anchors.left: parent.left
                anchors.leftMargin: 7
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.topMargin: 9
                anchors.bottomMargin: 9
                color: item.modelData.urgency === NotificationUrgency.Critical
                    ? Theme.red
                    : Theme.cyan
            }

            Column {
                id: itemColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 18
                anchors.rightMargin: 34
                anchors.topMargin: 9
                spacing: 2

                Text {
                    width: parent.width
                    text: item.modelData.appName || "Notification"
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    text: item.modelData.summary
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    visible: text.length > 0
                    text: item.modelData.body
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.top: parent.top
                anchors.topMargin: 7
                text: "󰅖"
                color: dismissMouse.containsMouse ? Theme.red : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11

                MouseArea {
                    id: dismissMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: section.dismiss(item.modelData)
                }
            }

        }
    }
}
