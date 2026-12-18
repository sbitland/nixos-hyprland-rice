import QtQuick

/** One chat bubble: user text, assistant markdown, thinking and tool calls. */
Rectangle {
    id: bubble

    required property var modelData

    readonly property var message: modelData
    property bool reasoningOpen: false

    width: parent ? parent.width : 0
    implicitHeight: body.implicitHeight + 14
    radius: 9
    color: message.role === "user" ? Theme.userBubble : "transparent"
    border.width: message.role === "user" ? 1 : 0
    border.color: Qt.rgba(122 / 255, 162 / 255, 247 / 255, 0.18)

    Column {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 9
        spacing: 6

        Row {
            spacing: 8

            Text {
                text: message.role === "user" ? "you" : (message.error ? "opencode · error" : "opencode")
                color: message.role === "user" ? Theme.blue : (message.error ? Theme.red : Theme.green)
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
            }

            Text {
                visible: message.time > 0
                text: Qt.formatTime(new Date(message.time), "HH:mm")
                color: Theme.dim
                font.family: Theme.fontFamily
                font.pixelSize: 9
            }

            Text {
                visible: message.pending === true && message.text.length === 0
                text: "thinking…"
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }

        // Collapsible reasoning / thinking trace from reasoning-capable models.
        Rectangle {
            visible: (message.reasoning || "").length > 0
            width: parent.width
            implicitHeight: reasoningHeader.height + (bubble.reasoningOpen ? reasoningText.implicitHeight + 6 : 0)
            radius: 6
            color: Qt.rgba(86 / 255, 95, 137 / 255, 0.16)

            Column {
                id: reasoningHeader
                width: parent.width

                MouseArea {
                    width: parent.width
                    height: 22
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bubble.reasoningOpen = !bubble.reasoningOpen

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 7
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Text {
                            text: bubble.reasoningOpen ? "▾" : "▸"
                            color: Theme.magenta
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                        Text {
                            text: "thinking"
                            color: Theme.magenta
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                        }
                    }
                }

                Text {
                    id: reasoningText
                    visible: bubble.reasoningOpen
                    width: parent.width - 14
                    x: 7
                    text: message.reasoning || ""
                    textFormat: Text.MarkdownText
                    wrapMode: Text.Wrap
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }

        // Tool calls: name + status, with the input on a second line while
        // it streams. This mirrors the TUI's tool activity display.
        Column {
            width: parent.width
            spacing: 4
            visible: (message.tools || []).length > 0

            Repeater {
                model: message.tools || []

                delegate: Rectangle {
                    required property var modelData

                    property var tool: modelData
                    width: parent.width
                    implicitHeight: toolText.implicitHeight + 8
                    radius: 5
                    color: Qt.rgba(68 / 255, 75 / 255, 106 / 255, 0.20)

                    Text {
                        id: toolText
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 4
                        text: {
                            const status = tool.status || "running";
                            const glyph = status === "completed" ? "✓" : (status === "error" ? "✗" : "•");
                            let line = glyph + " " + (tool.name || "tool") + "  " + status;
                            const input = String(tool.input || "").replace(/\s+/g, " ").slice(0, 110);
                            if (input)
                                line += "\n" + input;
                            if (tool.error)
                                line += "\n" + tool.error;
                            return line;
                        }
                        color: tool.status === "error" ? Theme.red : Theme.yellow
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                        wrapMode: Text.Wrap
                    }
                }
            }
        }

        Text {
            id: contentText
            width: parent.width
            visible: text.length > 0
            text: message.text || ""
            textFormat: Text.MarkdownText
            wrapMode: Text.Wrap
            color: message.role === "user" ? Theme.fg : Theme.white
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            lineHeight: 1.35
            onLinkActivated: link => Qt.openUrlExternally(link)
        }

        Text {
            visible: (message.error || "").length > 0
            width: parent.width
            text: "⚠ " + message.error
            color: Theme.red
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            wrapMode: Text.Wrap
        }
    }
}
