import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

import "components"

ShellRoot {
    id: root

    property string activeKind: ""
    property bool suppressVolume: true
    property bool suppressBrightness: true

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: root.sink ? root.sink.audio : null
    readonly property bool muted: root.audio ? root.audio.muted : false
    readonly property real volume: root.audio ? root.audio.volume : 0
    readonly property bool effectivelyMuted: root.muted || root.volume <= 0

    property int brightnessValue: 0
    property int brightnessMax: 0
    property bool brightnessAvailable: false
    readonly property real brightnessPercent: root.brightnessMax > 0
        ? root.brightnessValue / root.brightnessMax
        : 0

    function show(kind) {
        root.activeKind = kind;
        hideTimer.restart();
        if (kind === "brightness")
            brightnessRead.running = true;
    }

    function showVolume() {
        root.suppressVolume = false;
        root.show("volume");
    }

    function showBrightness() {
        root.suppressBrightness = false;
        root.show("brightness");
    }

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    // Avoid showing the popup on initial PipeWire sync.
    Timer {
        interval: 800
        running: true
        repeat: false
        onTriggered: root.suppressVolume = false
    }

    onVolumeChanged: {
        if (root.suppressVolume)
            return;
        root.show("volume");
    }

    onMutedChanged: {
        if (root.suppressVolume)
            return;
        root.show("volume");
    }

    Timer {
        id: hideTimer
        interval: 1600
        repeat: false
        onTriggered: root.activeKind = ""
    }

    // Brightness is read from the same source as the control center.
    Process {
        id: brightnessRead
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
                        const changed = root.brightnessAvailable
                            && (value !== root.brightnessValue || max !== root.brightnessMax);
                        root.brightnessValue = value;
                        root.brightnessMax = max;
                        root.brightnessAvailable = true;
                        if (root.suppressBrightness) {
                            root.suppressBrightness = false;
                        } else if (changed) {
                            root.show("brightness");
                        }
                    }
                }
            }
        }
        onExited: (code, status) => {
            if (code !== 0)
                root.brightnessAvailable = false;
        }
    }

    // Poll so external changes (keys, other apps) are reflected.
    Timer {
        interval: 300
        repeat: true
        running: true
        onTriggered: brightnessRead.running = true
    }

    IpcHandler {
        target: "osd"

        function showVolume() {
            root.showVolume();
        }

        function showBrightness() {
            root.showBrightness();
        }
    }

    PanelWindow {
        id: panel

        visible: root.activeKind !== ""
        anchors {
            top: true
            right: true
        }
        margins {
            top: 40
            right: 12
        }
        implicitWidth: 320
        implicitHeight: card.implicitHeight
        color: "transparent"
        exclusiveZone: -1
        focusable: false
        mask: Region { item: card }

        WlrLayershell.namespace: "quickshell:osd"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            id: card

            anchors.right: parent.right
            anchors.top: parent.top
            width: 320
            implicitHeight: content.implicitHeight + 24
            radius: 14
            color: Theme.card
            border.width: 1
            border.color: Theme.cardBorder

            opacity: root.activeKind !== "" ? 1 : 0
            scale: root.activeKind !== "" ? 1 : 0.98
            transformOrigin: Item.TopRight

            Behavior on opacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            Column {
                id: content
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 10

                    Text {
                        id: iconText
                        width: 24
                        text: root.activeKind === "brightness"
                            ? "󰃠"
                            : (root.effectivelyMuted ? "󰖁" : "󰕾")
                        color: root.activeKind === "brightness"
                            ? Theme.yellow
                            : (root.effectivelyMuted ? Theme.red : Theme.magenta)
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        anchors.verticalCenter: iconText.verticalCenter
                        text: root.activeKind === "brightness" ? "Brightness" : "Volume"
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                    }

                    Item { width: 1; height: 1 }

                    Text {
                        anchors.verticalCenter: iconText.verticalCenter
                        width: parent.width - iconText.width - 90 - 20
                        horizontalAlignment: Text.AlignRight
                        text: {
                            if (root.activeKind === "brightness")
                                return Math.round(root.brightnessPercent * 100) + "%";
                            if (root.effectivelyMuted)
                                return "Muted";
                            return Math.round(root.volume * 100) + "%";
                        }
                        color: root.activeKind === "brightness"
                            ? Theme.yellow
                            : (root.effectivelyMuted ? Theme.red : Theme.fg)
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                Item {
                    width: parent.width
                    height: 10

                    Rectangle {
                        id: track
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 8
                        radius: 4
                        color: Theme.track
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: track.height
                        radius: track.radius
                        width: {
                            const p = root.activeKind === "brightness"
                                ? root.brightnessPercent
                                : (root.effectivelyMuted ? 0 : Math.max(0, Math.min(1, root.volume)));
                            return track.width * p;
                        }
                        color: root.activeKind === "brightness"
                            ? Theme.yellow
                            : (root.effectivelyMuted ? Theme.red : Theme.magenta)

                        Behavior on width {
                            NumberAnimation { duration: 80; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }
}
