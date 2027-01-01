import QtQuick
import Quickshell.Io
import "../components"

// Fixed footer with the session/power actions. Each button closes the panel
// first and then runs its command, so the layer releases keyboard focus before
// hyprlock (or a logout) takes over.
Item {
    id: root

    implicitHeight: 58
    signal closeRequested

    property var pendingCommand: null

    readonly property var actions: [
        { icon: "󰌾", label: "Lock", color: Theme.blue, command: ["hyprlock"] },
        { icon: "󰒲", label: "Sleep", color: Theme.cyan, command: ["systemctl", "suspend"] },
        { icon: "󰍃", label: "Logout", color: Theme.magenta, command: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { icon: "󰜉", label: "Restart", color: Theme.yellow, command: ["systemctl", "reboot"] },
        { icon: "󰐥", label: "Shutdown", color: Theme.red, command: ["systemctl", "poweroff"] }
    ]

    function activate(command) {
        root.pendingCommand = command;
        root.closeRequested();
        actionTimer.restart();
    }

    Timer {
        id: actionTimer
        interval: 140
        repeat: false
        onTriggered: {
            powerProcess.command = root.pendingCommand;
            powerProcess.running = true;
        }
    }

    Process {
        id: powerProcess
    }

    Row {
        id: row
        anchors.fill: parent
        spacing: 6

        Repeater {
            model: root.actions

            delegate: Rectangle {
                id: button

                required property var modelData

                width: (row.width - row.spacing * (root.actions.length - 1)) / root.actions.length
                height: row.height
                radius: 10
                color: buttonMouse.containsMouse ? Theme.hover : "transparent"

                Column {
                    anchors.centerIn: parent
                    spacing: 3

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: button.modelData.icon
                        color: button.modelData.color
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: button.modelData.label
                        color: buttonMouse.containsMouse ? Theme.fg : Theme.muted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                MouseArea {
                    id: buttonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activate(button.modelData.command)
                }
            }
        }
    }
}
