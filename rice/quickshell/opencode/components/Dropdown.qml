import QtQuick
import Quickshell.Wayland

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
    readonly property bool popupVisible: popup.visible
    signal selected(var option)
    signal opened()

    function toggle() {
        if (popup.visible) {
            popup.visible = false;
        } else {
            popup.visible = true;
            control.opened();
        }
    }

    function close() {
        popup.visible = false;
    }

    width: 170
    height: 32
    radius: 7
    color: Theme.input
    border.width: 1
    border.color: Theme.cardBorder
    clip: false
    z: popup.visible ? 100 : 0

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
        anchors.leftMargin: 8
        anchors.rightMargin: 16
        spacing: 0

        Text {
            width: parent.width
            text: control.title
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 8
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            text: control.currentLabel
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            elide: Text.ElideRight
        }
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 7
        anchors.verticalCenter: parent.verticalCenter
        text: "⌄"
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 12
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: control.toggle()
    }

    Rectangle {
        id: popup
        visible: false
        z: 20
        anchors.top: control.bottom
        anchors.topMargin: 3
        anchors.left: control.left
        width: Math.max(control.width, 200)
        height: Math.min(control.popupHeight, 24 * Math.max(1, control.options.length) + 6)
        radius: 7
        // Translucent so the panel's Hyprland blur shows through.
        color: Qt.rgba(16 / 255, 17 / 255, 25 / 255, 0.78)
        border.width: 1
        border.color: Theme.cardBorder

        Flickable {
            anchors.fill: parent
            anchors.margins: 3
            clip: true
            contentWidth: width
            contentHeight: optionColumn.implicitHeight

            Column {
                id: optionColumn
                width: parent.width
                spacing: 1

                Repeater {
                    model: control.options

                    delegate: Rectangle {
                        required property var modelData

                        width: optionColumn.width
                        height: 24
                        radius: 5
                        color: modelData.value === control.value ? Theme.hover : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            text: modelData.label
                            color: modelData.value === control.value ? Theme.cyan : Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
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
