import QtQuick
import Quickshell.Networking
import "../components"

Card {
    id: section

    property bool active: false
    property int tick: 0
    property var pending: null

    icon: "󰤨"
    title: "Wi-Fi"
    accent: Theme.blue

    readonly property var wifi: {
        section.tick;
        const devices = Networking.devices.values;
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].type === DeviceType.Wifi)
                return devices[i];
        }
        return null;
    }

    readonly property var networks: {
        section.tick;
        if (!section.wifi)
            return [];
        const list = section.wifi.networks.values.slice();
        list.sort((a, b) =>
            (b.connected - a.connected) ||
            (b.known - a.known) ||
            (b.signalStrength - a.signalStrength));
        return list.slice(0, 8);
    }

    readonly property var current: {
        section.tick;
        if (!section.wifi)
            return null;
        const list = section.wifi.networks.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected)
                return list[i];
        }
        return null;
    }

    function signalIcon(strength) {
        if (strength >= 0.75) return "󰤨";
        if (strength >= 0.50) return "󰤥";
        if (strength >= 0.25) return "󰤢";
        return "󰤟";
    }

    function secured(network) {
        return network.security !== WifiSecurityType.Open
            && network.security !== WifiSecurityType.Owe;
    }

    function select(network) {
        if (!network || network.connected)
            return;
        if (network.known || !section.secured(network)) {
            network.connect();
            return;
        }
        section.pending = network;
        password.text = "";
        password.forceActiveFocus();
    }

    function submitPassword() {
        if (!section.pending)
            return;
        section.pending.connectWithPsk(password.text);
        section.pending = null;
    }

    function scan() {
        if (section.wifi)
            section.wifi.scannerEnabled = true;
    }

    onActiveChanged: {
        if (section.active)
            section.scan();
        else
            section.pending = null;
    }

    Timer {
        interval: 2000
        repeat: true
        running: section.active
        onTriggered: section.tick++
    }

    Timer {
        interval: 12000
        repeat: true
        running: section.active
        onTriggered: section.scan()
    }

    headerRight: ToggleSwitch {
        checked: Networking.wifiEnabled
        onToggled: value => Networking.wifiEnabled = value
    }

    Text {
        width: parent.width
        font.family: Theme.fontFamily
        font.pixelSize: 12
        color: !Networking.wifiEnabled ? Theme.muted
             : (section.current ? Theme.green : Theme.muted)
        text: !Networking.wifiEnabled ? "Wi-Fi is off"
            : (section.current
                ? "Connected to " + section.current.name
                : (section.networks.length > 0 ? "Not connected" : "Scanning for networks…"))
    }

    Rectangle {
        width: parent.width
        height: 34
        radius: 8
        visible: section.pending !== null
        color: Theme.input
        border.width: 1
        border.color: Theme.blue

        TextInput {
            id: password
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
            echoMode: TextInput.Password
            selectByMouse: true
            onAccepted: section.submitPassword()

            Keys.onEscapePressed: event => {
                section.pending = null;
                event.accepted = true;
            }

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: password.text.length === 0 && section.pending !== null
                text: section.pending ? "Password for " + section.pending.name : ""
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    Repeater {
        model: Networking.wifiEnabled ? section.networks : []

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
                id: signal
                anchors.left: parent.left
                anchors.leftMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: section.signalIcon(row.modelData.signalStrength)
                color: row.modelData.connected ? Theme.green : Theme.blue
                font.family: Theme.fontFamily
                font.pixelSize: 14
            }

            Text {
                id: lock
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                visible: section.secured(row.modelData)
                text: "󰌾"
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }

            Text {
                id: name
                anchors.left: signal.right
                anchors.right: lock.left
                anchors.leftMargin: 9
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.name
                color: row.modelData.connected ? Theme.green : Theme.fg
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: row.modelData.connected
                elide: Text.ElideRight
            }

            Text {
                anchors.right: name.right
                anchors.verticalCenter: parent.verticalCenter
                visible: row.modelData.stateChanging
                text: "…"
                color: Theme.yellow
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: section.select(row.modelData)
            }
        }
    }

    Text {
        width: parent.width
        visible: Networking.wifiEnabled && section.networks.length === 0
        text: "No networks found"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }
}
