import QtQuick

/**
 * Small theme-matched dropdown used for model and agent selection.
 * `options` is an array of objects with `label` and `value`.
 */
Rectangle {
    id: control

    property string title: ""
    property var options: []
    property var value: null
    property string placeholder: "—"
    property int popupHeight: 240
    signal selected(var option)

    width: 170
    height: 40
    radius: 8
    color: Theme.input
    border.width: 1
    border.color: Theme.cardBorder
    clip: false

    readonly property string currentLabel: {
        for (const option of (control.options || [])) {
            if (option.value === control.value)
                return option.label;
        }
        return control.placeholder;
    }

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: 9
        anchors.rightMargin: 9
        spacing: 1

        Text {
            width: parent.width
            text: control.title
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 9
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: control.currentLabel
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            elide: Text.ElideRight
        }
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: "⌄"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 14
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: popup.visible = !popup.visible
    }

    Rectangle {
        id: popup
        visible: false
        z: 20
        anchors.top: control.bottom
        anchors.topMargin: 4
        anchors.left: control.left
        width: Math.max(control.width, 220)
        height: Math.min(control.popupHeight, 34 * Math.max(1, control.options.length) + 8)
        radius: 9
        color: Theme.bg
        border.width: 1
        border.color: Theme.cardBorder

        Flickable {
            anchors.fill: parent
            anchors.margins: 4
            clip: true
            contentWidth: width
            contentHeight: optionColumn.implicitHeight

            Column {
                id: optionColumn
                width: parent.width
                spacing: 2

                Repeater {
                    model: control.options

                    delegate: Rectangle {
                        required property var modelData

                        width: optionColumn.width
                        height: 30
                        radius: 6
                        color: modelData.value === control.value ? Theme.hover : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            text: modelData.label
                            color: modelData.value === control.value ? Theme.cyan : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 1
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                control.selected(modelData);
                                popup.visible = false;
                            }
                        }
                    }
                }
            }
        }
    }
}
