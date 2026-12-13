import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

import "components"
import "sections"

ShellRoot {
    id: root

    property bool opened: false
    property bool dnd: false
    property var toasts: []

    function open() {
        root.opened = true;
    }

    function close() {
        root.opened = false;
    }

    function toggle() {
        root.opened = !root.opened;
    }

    function pushToast(notification) {
        if (root.dnd)
            return;
        const next = root.toasts.slice();
        next.unshift(notification);
        root.toasts = next.slice(0, 3);
    }

    function dropToast(notification) {
        root.toasts = root.toasts.filter(item => item !== notification);
    }

    onOpenedChanged: {
        if (root.opened)
            panelFocus.forceActiveFocus();
    }

    onDndChanged: {
        if (root.dnd)
            root.toasts = [];
    }

    IpcHandler {
        target: "controlCenter"

        function toggle() {
            root.toggle();
        }

        function open() {
            root.open();
        }

        function close() {
            root.close();
        }
    }

    NotificationServer {
        id: notificationServer

        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: true
        actionsSupported: true

        onNotification: notification => {
            notification.tracked = true;
            root.pushToast(notification);
        }
    }

    // Main control center surface. It spans the whole output (below Waybar)
    // and exposes only a card-sized opaque region, so Hyprland's layer blur
    // is limited to the card itself.
    PanelWindow {
        id: panel

        visible: root.opened
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        margins {
            top: 32
        }
        color: "transparent"
        exclusiveZone: -1
        focusable: root.opened

        WlrLayershell.namespace: "quickshell:controlcenter"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        FocusScope {
            id: panelFocus
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }

            Rectangle {
                id: sheet

                width: Math.min(380, panel.width - 24)
                height: Math.min(panel.height - 16, 690)
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 12
                anchors.topMargin: 8

                radius: 16
                color: Theme.card
                border.width: 1
                border.color: Theme.cardBorder

                opacity: root.opened ? 1 : 0
                scale: root.opened ? 1 : 0.97
                transformOrigin: Item.TopRight

                Behavior on opacity {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }

                // Swallow clicks inside the card so they do not reach the
                // full-screen click-away area.
                MouseArea {
                    anchors.fill: parent
                    onClicked: {}
                }

                Item {
                    id: titleRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 16
                    anchors.rightMargin: 12
                    anchors.topMargin: 13
                    height: 26

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Control Center"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        font.bold: true
                    }

                    IconButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰅖"
                        onClicked: root.close()
                    }
                }

                Rectangle {
                    id: separator
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: titleRow.bottom
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.topMargin: 8
                    height: 1
                    color: Theme.dim
                }

                Flickable {
                    id: scroll
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: separator.bottom
                    anchors.bottom: footerSeparator.top
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 10
                    anchors.bottomMargin: 10

                    contentWidth: width
                    contentHeight: sections.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    Column {
                        id: sections
                        width: scroll.width
                        spacing: 10

                        WifiSection {
                            width: sections.width
                            active: root.opened
                        }

                        BluetoothSection {
                            width: sections.width
                            active: root.opened
                        }

                        SoundSection {
                            width: sections.width
                        }

                        BrightnessSection {
                            width: sections.width
                            active: root.opened
                        }

                        NotificationsSection {
                            width: sections.width
                            active: root.opened
                            server: notificationServer
                            dnd: root.dnd
                            onDndRequested: value => root.dnd = value
                        }
                    }
                }

                Rectangle {
                    id: footerSeparator
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: powerRow.top
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 8
                    height: 1
                    color: Theme.dim
                }

                PowerRow {
                    id: powerRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.bottomMargin: 8
                    onCloseRequested: root.close()
                }
            }
        }
    }

    // Notification popups. They sit just under Waybar and use their own
    // layer namespace so the same blur rule can be applied.
    PanelWindow {
        id: toastPanel

        visible: root.toasts.length > 0 && !root.opened
        anchors {
            top: true
            right: true
        }
        margins {
            top: 32
            right: 10
        }
        implicitWidth: 340
        implicitHeight: toastColumn.implicitHeight
        color: "transparent"
        exclusiveZone: -1
        focusable: false

        WlrLayershell.namespace: "quickshell:notifications"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Column {
            id: toastColumn
            width: parent.width
            spacing: 8

            Repeater {
                model: root.toasts

                delegate: Rectangle {
                    id: toast

                    required property var modelData

                    width: toastColumn.width
                    implicitHeight: toastBody.implicitHeight + 18
                    radius: 10
                    color: Theme.card
                    border.width: 1
                    border.color: Theme.cardBorder

                    Rectangle {
                        width: 3
                        radius: 2
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 9
                        anchors.bottomMargin: 9
                        color: toast.modelData.urgency === NotificationUrgency.Critical
                            ? Theme.red
                            : Theme.blue
                    }

                    Column {
                        id: toastBody
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 19
                        anchors.rightMargin: 12
                        anchors.topMargin: 9
                        spacing: 2

                        Text {
                            width: parent.width
                            text: toast.modelData.appName || "Notification"
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: toast.modelData.summary
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: text.length > 0
                            text: toast.modelData.body
                            color: Theme.muted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.dropToast(toast.modelData)
                    }

                    Timer {
                        interval: 5000
                        running: true
                        onTriggered: root.dropToast(toast.modelData)
                    }
                }
            }
        }
    }
}
