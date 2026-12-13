import QtQuick

Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property color fillColor: Theme.blue

    signal moved(real value)

    implicitHeight: 22

    readonly property real fraction: {
        const span = root.to - root.from;
        if (span <= 0) return 0;
        return Math.max(0, Math.min(1, (root.value - root.from) / span));
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.track
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: track.width * root.fraction
        height: track.height
        radius: track.radius
        color: root.fillColor
    }

    Rectangle {
        width: 14
        height: 14
        radius: 7
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(root.width - width, root.fraction * root.width - width / 2))
        color: Theme.fg
        border.width: 2
        border.color: Theme.bg
    }

    MouseArea {
        id: area
        anchors.fill: parent
        anchors.topMargin: -6
        anchors.bottomMargin: -6
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function pick(mouseX) {
            const f = Math.max(0, Math.min(1, mouseX / width));
            root.moved(root.from + f * (root.to - root.from));
        }

        onPressed: mouse => pick(mouse.x)
        onPositionChanged: mouse => {
            if (pressed) pick(mouse.x);
        }
    }
}
