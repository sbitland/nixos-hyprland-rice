import QtQuick

// A translucent, rounded section container. Children declared on the Card go
// into a vertical column in the body; headerRight holds controls in the title
// row (toggles, buttons, ...).
Rectangle {
    id: root

    default property alias content: body.data
    property alias headerRight: headerRightRow.data
    property string icon: ""
    property string title: ""
    property color accent: Theme.blue

    implicitHeight: layout.implicitHeight + 28
    radius: 12
    color: Theme.card
    border.width: 1
    border.color: Theme.cardBorder

    Column {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        Item {
            id: header
            width: parent.width
            implicitHeight: 22

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    text: root.icon
                    visible: root.icon.length > 0
                    color: root.accent
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: root.title
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                id: headerRightRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
            }
        }

        Column {
            id: body
            width: parent.width
            spacing: 8
        }
    }
}
