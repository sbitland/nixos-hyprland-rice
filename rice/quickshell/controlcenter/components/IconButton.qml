import QtQuick

Item {
    id: root

    property string icon: ""
    property color color: Theme.fg
    property int iconSize: 16
    signal clicked

    implicitWidth: 30
    implicitHeight: 26

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: area.containsMouse ? Theme.hover : "transparent"
    }

    Text {
        anchors.centerIn: parent
        text: root.icon
        color: root.color
        font.family: Theme.fontFamily
        font.pixelSize: root.iconSize
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
