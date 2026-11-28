import QtQuick
import QtQuick.Controls

Rectangle {
    id: root
    width: 1920
    height: 1080

    // --- Background ---
    Image {
        id: bg
        anchors.fill: parent
        source: "background.jpg"
        fillMode: Image.PreserveAspectCrop
    }

    // --- Clock & Date (Timer) ---
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            timeLabel.text = Qt.formatDateTime(new Date(), "hh:mm")
            dateLabel.text = Qt.formatDateTime(new Date(), "dddd, MMMM dd")
        }
    }

    // --- Day-Month-Date (position: 0, 250) ---
    Text {
        id: dateLabel
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -250
        color: "#B3E3E3E3" // rgba(227, 227, 227, 0.7)
        font.pixelSize: 25
        font.family: "JetBrainsMono Nerd Font"
    }

    // --- Time (position: 0, 150) ---
    Text {
        id: timeLabel
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -150
        color: "#B3E3E3E3"
        font.pixelSize: 120
        font.family: "JetBrainsMono Nerd Font"
    }

    // --- User Box & Label (position: 0, -50) ---
    Rectangle {
        id: userBox
        width: 300
        height: 60
        radius: 30
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 50
        color: "#1AFFFFFF" // rgba(255, 255, 255, 0.1)

        Text {
            anchors.centerIn: parent
            text: "󱄅 " + (userModel.lastUser || "")
            color: "#CCE7E7E7" // rgba(231, 231, 231, 0.8)
            font.pixelSize: 18
            font.family: "JetBrainsMono Nerd Font"
        }
    }

    // --- Input Field (position: 0, -130) ---
    Rectangle {
        id: inputContainer
        width: 300
        height: 60
        radius: 30
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 130
        color: "#1AFFFFFF"

        TextField {
            id: passwordField
            anchors.fill: parent
            anchors.margins: 5
            echoMode: TextInput.Password
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            color: "#C8C8C8" // rgb(200, 200, 200)
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 18
            background: Item {}
            placeholderText: "Password"
            placeholderTextColor: "#99FFFFFF"
            focus: true

            onAccepted: {
                sddm.login(userModel.lastUser, passwordField.text, sessionModel.lastIndex)
            }
        }
    }

    // --- Bottom Power Buttons ---
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 80
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 120

        // Suspend
        Text {
            text: "󰤄"
            color: "#99FFFFFF"
            font.pixelSize: 45
            font.family: "JetBrainsMono Nerd Font"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.suspend()
            }
        }

        // Reboot
        Text {
            text: "󰜉"
            color: "#99FFFFFF"
            font.pixelSize: 45
            font.family: "JetBrainsMono Nerd Font"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.reboot()
            }
        }

        // Power Off
        Text {
            text: "󰐥"
            color: "#99FFFFFF"
            font.pixelSize: 45
            font.family: "JetBrainsMono Nerd Font"
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sddm.powerOff()
            }
        }
    }
}
