import QtQuick

Rectangle {
    id: button

    property string glyph: ""
    property string tooltip: ""
    property color glyphColor: Theme.muted
    property color hoverColor: Theme.hover
    property bool active: false
    signal clicked()

    width: 28
    height: 28
    radius: 7
    color: active ? Theme.hover : "transparent"

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.glyphColor
        font.family: Theme.fontFamily
        font.pixelSize: 15
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: button.color = button.hoverColor
        onExited: button.color = button.active ? Theme.hover : "transparent"
        onClicked: button.clicked()
    }
}
