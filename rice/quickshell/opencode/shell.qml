import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

import "components"
import "services"

/**
 * GUI front-end for the local OpenCode service. OpenCode owns the sessions,
 * models, tools and permissions; this shell is only a view/controller.
 */
ShellRoot {
    id: root

    property bool opened: false

    function open() {
        root.opened = true;
    }

    function close() {
        root.opened = false;
    }

    function toggle() {
        root.opened = !root.opened;
    }

    function refKey(ref) {
        if (!ref)
            return "";
        return (ref.providerID || "") + "/" + (ref.id || "");
    }

    function submit() {
        const text = input.text.trim();
        if (!text)
            return;
        OpenCode.send(text);
        input.text = "";
    }

    onOpenedChanged: {
        if (root.opened) {
            OpenCode.retry();
            OpenCode.refreshAll();
            input.forceActiveFocus();
        }
    }

    IpcHandler {
        target: "opencodeChat"

        function toggle() { root.toggle(); }
        function open() { root.open(); }
        function close() { root.close(); }
    }

    GlobalShortcut {
        name: "opencodeChatToggle"
        description: "Toggle the OpenCode chat panel"
        onPressed: root.toggle()
    }

    PanelWindow {
        id: panel

        visible: root.opened
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        margins {
            // Sit below Waybar (28px) so the card aligns with the window area.
            top: 28
        }
        color: "transparent"
        exclusiveZone: -1
        focusable: root.opened

        WlrLayershell.namespace: "quickshell:opencode"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.opened
            ? WlrKeyboardFocus.Exclusive
            : WlrKeyboardFocus.None

        FocusScope {
            id: panelFocus
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: root.close()

            // Click-away surface. The card below swallows its own clicks.
            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }

            Rectangle {
                id: card
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.topMargin: 12
                anchors.leftMargin: 12
                anchors.bottomMargin: 12
                width: Math.min(460, parent.width - 24)
                radius: 16
                color: Theme.card
                border.width: 1
                border.color: Theme.cardBorder

                opacity: root.opened ? 1 : 0
                scale: root.opened ? 1 : 0.98
                transformOrigin: Item.TopLeft

                Behavior on opacity {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        modelDropdown.close();
                        agentDropdown.close();
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    // ---------------- Header ----------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: OpenCode.status === "online" ? Theme.green : Theme.red
                            }

                            Text {
                                text: "opencode"
                                color: Theme.cyan
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.bold: true
                            }

                            Text {
                                Layout.fillWidth: true
                                text: OpenCode.statusMessage
                                color: Theme.muted
                                font.family: Theme.fontFamily
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }

                            IconButton {
                                glyph: ""
                                tooltip: "New chat"
                                glyphColor: Theme.green
                                onClicked: OpenCode.newSession()
                            }

                            IconButton {
                                glyph: "󰅖"
                                tooltip: "Close"
                                glyphColor: Theme.muted
                                onClicked: root.close()
                            }
                        }
                    }

                    // ---------------- Model / agent toolbar ----------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        color: "transparent"
                        z: (modelDropdown.popupVisible || agentDropdown.popupVisible) ? 50 : 0

                        RowLayout {
                            anchors.fill: parent
                            spacing: 6

                            Dropdown {
                                id: modelDropdown
                                Layout.preferredWidth: 180
                                title: "MODEL"
                                placeholder: "default"
                                options: (OpenCode.models || []).map(m => ({
                                    label: m.name || (m.providerID + " / " + m.modelID),
                                    value: root.refKey({ id: m.modelID, providerID: m.providerID }),
                                    model: m
                                }))
                                value: root.refKey(OpenCode.model)
                                onSelected: option => OpenCode.selectModel(option.model)
                                onOpened: agentDropdown.close()
                            }

                            Dropdown {
                                id: agentDropdown
                                Layout.preferredWidth: 130
                                title: "AGENT"
                                placeholder: "default"
                                options: (OpenCode.agents || []).map(a => ({
                                    label: a.name || a.id,
                                    value: a.id
                                }))
                                value: OpenCode.agent
                                onSelected: option => OpenCode.selectAgent(option.value)
                                onOpened: modelDropdown.close()
                            }

                            Item { Layout.fillWidth: true }

                            IconButton {
                                glyph: "󰒃"
                                tooltip: "Compact context"
                                onClicked: OpenCode.compact()
                            }
                        }
                    }

                    // ---------------- Status / permission banner ----------------
                    Rectangle {
                        Layout.fillWidth: true
                        visible: OpenCode.status !== "online"
                            || OpenCode.noticeText.length > 0
                            || OpenCode.pendingPermissions.length > 0
                        implicitHeight: bannerColumn.implicitHeight + 12
                        radius: 8
                        color: Qt.rgba(224 / 255, 175 / 255, 104 / 255, 0.12)
                        border.width: 1
                        border.color: Qt.rgba(224 / 255, 175 / 255, 104 / 255, 0.35)

                        Column {
                            id: bannerColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 6
                            spacing: 5

                            Text {
                                width: parent.width
                                visible: OpenCode.noticeText.length > 0
                                text: "⚠ " + OpenCode.noticeText
                                color: Theme.red
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                wrapMode: Text.Wrap
                            }

                            Text {
                                width: parent.width
                                visible: OpenCode.status !== "online"
                                text: "⚠ " + OpenCode.statusMessage
                                color: Theme.yellow
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                wrapMode: Text.Wrap
                            }

                            RowLayout {
                                width: parent.width
                                visible: OpenCode.status !== "online"

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    radius: 5
                                    color: Theme.hover
                                    width: 54
                                    height: 22

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Retry"
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: OpenCode.retry()
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                visible: OpenCode.pendingPermissions.length > 0
                                text: {
                                    const request = OpenCode.pendingPermissions[0];
                                    if (!request)
                                        return "";
                                    const resources = (request.resources || []).join(", ");
                                    return "Permission: " + (request.message || request.action)
                                        + (resources ? "\n" + resources.slice(0, 140) : "");
                                }
                                color: Theme.yellow
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                wrapMode: Text.Wrap
                            }

                            RowLayout {
                                width: parent.width
                                visible: OpenCode.pendingPermissions.length > 0
                                spacing: 6

                                Repeater {
                                    model: [
                                        { label: "Allow", decision: "once" },
                                        { label: "Always", decision: "always" },
                                        { label: "Reject", decision: "reject" }
                                    ]

                                    delegate: Rectangle {
                                        required property var modelData

                                        radius: 5
                                        color: Theme.hover
                                        width: 62
                                        height: 22

                                        Text {
                                            id: labelText
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: modelData.decision === "reject" ? Theme.red : Theme.fg
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                const request = OpenCode.pendingPermissions[0];
                                                if (request)
                                                    OpenCode.replyPermission(request.id, modelData.decision);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------------- Sessions + conversation ----------------
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 140
                            Layout.fillHeight: true
                            radius: 10
                            color: Qt.rgba(16 / 255, 17 / 255, 25 / 255, 0.55)
                            border.width: 1
                            border.color: Theme.cardBorder
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 7
                                spacing: 5

                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 22

                                    Text {
                                        text: "SESSIONS"
                                        color: Theme.muted
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 9
                                        font.bold: true
                                    }

                                    Item { Layout.fillWidth: true }

                                    Text {
                                        text: "+"
                                        color: Theme.green
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 16
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: OpenCode.newSession()
                                        }
                                    }
                                }

                                ListView {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 4
                                    model: OpenCode.sessions

                                    delegate: Rectangle {
                                        width: ListView.view.width
                                        height: 44
                                        radius: 7
                                        color: modelData.id === OpenCode.currentSessionId ? Theme.hover : "transparent"

                                        required property var modelData

                                        Text {
                                            anchors.left: parent.left
                                            anchors.right: deleteArea.left
                                            anchors.top: parent.top
                                            anchors.margins: 6
                                            text: modelData.title || "Untitled"
                                            color: modelData.id === OpenCode.currentSessionId ? Theme.cyan : Theme.fg
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 6
                                            text: Qt.formatDateTime(new Date(modelData.time?.updated || 0), "MM-dd HH:mm")
                                            color: Theme.dim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 8
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: OpenCode.openSession(modelData.id)
                                        }

                                        Item {
                                            id: deleteArea
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            width: 20
                                            height: 20

                                            Text {
                                                anchors.centerIn: parent
                                                text: "×"
                                                color: Theme.dim
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 13
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: OpenCode.deleteSession(modelData.id)
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: OpenCode.usage?.tokens
                                        ? "tokens " + (OpenCode.usage.tokens.input || 0) + " / " + (OpenCode.usage.tokens.output || 0)
                                        : (OpenCode.usage?.cost ? "$" + Number(OpenCode.usage.cost).toFixed(4) : "")
                                    color: Theme.dim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 8
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: "transparent"
                            clip: true

                            Flickable {
                                id: chatFlick
                                anchors.fill: parent
                                contentWidth: width
                                contentHeight: chatColumn.implicitHeight
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                flickableDirection: Flickable.VerticalFlick

                                Column {
                                    id: chatColumn
                                    width: chatFlick.width
                                    spacing: 10

                                    Repeater {
                                        model: OpenCode.messages

                                        delegate: Message {
                                            width: chatColumn.width
                                        }
                                    }
                                }
                            }

                            // Welcome state while there is no conversation yet.
                            Column {
                                anchors.centerIn: parent
                                visible: OpenCode.messages.length === 0
                                spacing: 8

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ""
                                    color: Theme.green
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 34
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Chat with OpenCode"
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    font.bold: true
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "Same sessions, models, tools and permissions as the TUI.\nEnter sends · Shift+Enter adds a line · / runs a command"
                                    color: Theme.muted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            Connections {
                                target: OpenCode
                                function onMessagesChanged() {
                                    Qt.callLater(() => {
                                        chatFlick.contentY = Math.max(0, chatFlick.contentHeight - chatFlick.height);
                                    });
                                }
                            }
                        }
                    }

                    // ---------------- Composer ----------------
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        radius: 10
                        color: Theme.input
                        border.width: 1
                        border.color: Theme.cardBorder

                        TextEdit {
                            id: input
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.right: sendButton.left
                            anchors.margins: 8
                            wrapMode: TextEdit.Wrap
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            selectByMouse: true
                            selectedTextColor: Theme.bg
                            selectionColor: Theme.blue

                            Keys.onReturnPressed: event => {
                                if (!(event.modifiers & Qt.ShiftModifier)) {
                                    event.accepted = true;
                                    root.submit();
                                }
                            }
                            Keys.onEscapePressed: root.close()
                        }

                        Text {
                            anchors.left: input.left
                            anchors.top: input.top
                            visible: input.text.length === 0
                            text: "Message opencode…"
                            color: Theme.dim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                        }

                        Rectangle {
                            id: sendButton
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.rightMargin: 7
                            width: 42
                            height: 42
                            radius: 8
                            color: OpenCode.busy ? Qt.rgba(247 / 255, 118 / 255, 142 / 255, 0.16) : Theme.hover

                            Text {
                                anchors.centerIn: parent
                                text: OpenCode.busy ? "■" : "➤"
                                color: OpenCode.busy ? Theme.red : Theme.cyan
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (OpenCode.busy)
                                        OpenCode.interrupt();
                                    else
                                        root.submit();
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Enter send · Shift+Enter newline · / command · Esc close"
                        color: Theme.dim
                        font.family: Theme.fontFamily
                        font.pixelSize: 8
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
