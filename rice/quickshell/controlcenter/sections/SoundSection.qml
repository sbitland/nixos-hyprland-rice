import QtQuick
import Quickshell.Services.Pipewire
import "../components"

Card {
    id: section

    icon: "󰕾"
    title: "Sound"
    accent: Theme.magenta

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: section.sink ? section.sink.audio : null
    readonly property bool muted: section.audio ? section.audio.muted : false
    readonly property real volume: section.audio ? section.audio.volume : 0

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    function setVolume(value) {
        if (!section.audio)
            return;
        if (section.audio.muted)
            section.audio.muted = false;
        section.audio.volume = Math.max(0, Math.min(1, value));
    }

    Item {
        width: parent.width
        height: 28

        IconButton {
            id: muteButton
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            icon: section.muted ? "󰖁" : "󰕾"
            color: section.muted ? Theme.red : Theme.magenta
            iconSize: 17
            onClicked: {
                if (section.audio)
                    section.audio.muted = !section.audio.muted;
            }
        }

        Text {
            id: percent
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            horizontalAlignment: Text.AlignRight
            text: Math.round(section.volume * 100) + "%"
            color: section.muted ? Theme.red : Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 12
        }

        Slider {
            anchors.left: muteButton.right
            anchors.right: percent.left
            anchors.leftMargin: 8
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            value: section.muted ? 0 : section.volume
            fillColor: section.muted ? Theme.red : Theme.magenta
            onMoved: value => section.setVolume(value)
        }
    }

    Text {
        width: parent.width
        visible: !section.audio
        text: Pipewire.ready ? "No audio output" : "Connecting to PipeWire…"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }
}
