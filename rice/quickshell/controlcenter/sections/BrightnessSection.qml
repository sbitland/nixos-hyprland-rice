import QtQuick
import Quickshell.Io
import "../components"

Card {
    id: section

    property bool active: false
    property int rawValue: 0
    property int rawMax: 0
    property int applyValue: 0
    property bool available: true

    icon: "󰃠"
    title: "Brightness"
    accent: Theme.yellow

    readonly property real percent: section.rawMax > 0
        ? section.rawValue / section.rawMax
        : 0

    function preview(value) {
        if (section.rawMax <= 0)
            return;
        const raw = Math.max(1, Math.round(value * section.rawMax));
        section.rawValue = raw;
        section.applyValue = raw;
        applyTimer.restart();
    }

    onActiveChanged: {
        if (section.active)
            readProcess.running = true;
    }

    Component.onCompleted: readProcess.running = true

    Timer {
        interval: 3000
        repeat: true
        running: section.active && !applyTimer.running
        onTriggered: readProcess.running = true
    }

    Timer {
        id: applyTimer
        interval: 70
        repeat: false
        onTriggered: {
            writeProcess.command = ["brightnessctl", "-q", "set", String(section.applyValue)];
            writeProcess.running = true;
        }
    }

    Process {
        id: readProcess
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const line = text.trim().split("\n")[0];
                const parts = line.split(",");
                if (parts.length >= 5) {
                    const value = Number(parts[2]);
                    const max = Number(parts[4]);
                    if (max > 0) {
                        section.rawValue = value;
                        section.rawMax = max;
                        section.available = true;
                    }
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                section.available = false;
        }
    }

    Process {
        id: writeProcess
        command: ["brightnessctl", "-q", "set", "0"]
    }

    Item {
        width: parent.width
        height: 28

        Text {
            id: icon
            anchors.left: parent.left
            anchors.leftMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            text: "󰃠"
            color: Theme.yellow
            font.family: Theme.fontFamily
            font.pixelSize: 17
        }

        Text {
            id: percentText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            horizontalAlignment: Text.AlignRight
            text: Math.round(section.percent * 100) + "%"
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Slider {
            anchors.left: icon.right
            anchors.right: percentText.left
            anchors.leftMargin: 8
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            value: section.percent
            fillColor: Theme.yellow
            onMoved: value => section.preview(value)
        }
    }

    Text {
        width: parent.width
        visible: !section.available
        text: "Brightness control unavailable"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }
}
