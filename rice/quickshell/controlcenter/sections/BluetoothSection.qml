import QtQuick
import Quickshell.Bluetooth
import "../components"

Card {
    id: section

    property bool active: false
    property int tick: 0

    icon: "󰂯"
    title: "Bluetooth"
    accent: Theme.magenta

    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property var devices: {
        section.tick;
        if (!section.adapter || !section.adapter.enabled)
            return [];
        const all = Bluetooth.devices.values.slice();
        const named = all.filter(device => (device.name && device.name.length > 0)
            || (device.deviceName && device.deviceName.length > 0));
        named.sort((a, b) =>
            (b.connected - a.connected) ||
            (b.paired - a.paired) ||
            section.deviceName(a).localeCompare(section.deviceName(b)));
        return named.slice(0, 6);
    }

    readonly property int connectedCount: {
        section.tick;
        let count = 0;
        const all = Bluetooth.devices.values;
        for (let i = 0; i < all.length; i++) {
            if (all[i].connected)
                count++;
        }
        return count;
    }

    function deviceName(device) {
        if (!device)
            return "";
        if (device.name && device.name.length > 0)
            return device.name;
        if (device.deviceName && device.deviceName.length > 0)
            return device.deviceName;
        return device.address;
    }

    function status(device) {
        if (device.connected) {
            if (device.batteryAvailable)
                return Math.round(device.battery * 100) + "%";
            return "Connected";
        }
        if (device.pairing)
            return "Pairing…";
        if (device.paired)
            return "Paired";
        return "Available";
    }

    function activate(device) {
        if (!device)
            return;
        if (device.connected)
            device.disconnect();
        else if (device.paired)
            device.connect();
        else
            device.pair();
    }

    Timer {
        interval: 2000
        repeat: true
        running: section.active
        onTriggered: section.tick++
    }

    headerRight: ToggleSwitch {
        checked: section.adapter ? section.adapter.enabled : false
        onToggled: value => {
            if (section.adapter)
                section.adapter.enabled = value;
        }
    }

    Text {
        width: parent.width
        font.family: Theme.fontFamily
        font.pixelSize: 12
        color: !section.adapter ? Theme.red
             : (section.adapter.enabled ? Theme.green : Theme.muted)
        text: !section.adapter ? "No Bluetooth adapter"
            : (!section.adapter.enabled ? "Bluetooth is off"
                : (section.connectedCount > 0
                    ? section.connectedCount + " device" + (section.connectedCount === 1 ? "" : "s") + " connected"
                    : "Not connected"))
    }

    Item {
        width: parent.width
        height: 18
        visible: section.adapter && section.adapter.enabled

        Text {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: section.adapter && section.adapter.discovering ? "Scanning…" : "Nearby devices"
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Text {
            id: scanButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: section.adapter && section.adapter.discovering ? "Stop scan" : "Scan"
            color: scanMouse.containsMouse ? Theme.white : Theme.blue
            font.family: Theme.fontFamily
            font.pixelSize: 11

            MouseArea {
                id: scanMouse
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (section.adapter)
                        section.adapter.discovering = !section.adapter.discovering;
                }
            }
        }
    }

    Repeater {
        model: section.devices

        delegate: Item {
            id: row
            required property var modelData

            width: parent.width
            height: 32

            Rectangle {
                anchors.fill: parent
                radius: 8
                color: row.modelData.connected
                    ? Theme.hover
                    : (rowMouse.containsMouse ? Theme.hover : "transparent")
            }

            Text {
                id: deviceIcon
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.connected ? "󰂱" : "󰂯"
                color: row.modelData.connected ? Theme.magenta : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 14
            }

            Text {
                id: deviceName
                anchors.left: deviceIcon.right
                anchors.right: deviceStatus.left
                anchors.leftMargin: 9
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: section.deviceName(row.modelData)
                color: row.modelData.connected ? Theme.magenta : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: row.modelData.connected
                elide: Text.ElideRight
            }

            Text {
                id: deviceStatus
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: section.status(row.modelData)
                color: row.modelData.connected ? Theme.green : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: section.activate(row.modelData)
            }
        }
    }

    Text {
        width: parent.width
        visible: section.adapter && section.adapter.enabled && section.devices.length === 0
        text: section.adapter && section.adapter.discovering ? "Looking for devices…" : "No devices"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }
}
