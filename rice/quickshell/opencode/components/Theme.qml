pragma Singleton

import QtQuick

// Tokyo Night palette, kept in sync with the Waybar/Hyprland theme and the
// control center shell so all surfaces share one look.
QtObject {
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 12

    readonly property color bg: "#101119"
    readonly property color fg: "#a9b1d6"
    readonly property color muted: "#565f89"
    readonly property color dim: "#444b6a"
    readonly property color blue: "#7aa2f7"
    readonly property color magenta: "#ad8ee6"
    readonly property color cyan: "#0db9d7"
    readonly property color green: "#9ece6a"
    readonly property color yellow: "#e0af68"
    readonly property color red: "#f7768e"
    readonly property color white: "#ffffff"

    // Semi-transparent card so Hyprland's layer blur shows through.
    readonly property color card: Qt.rgba(16 / 255, 17 / 255, 25 / 255, 0.78)
    readonly property color cardBorder: Qt.rgba(68 / 255, 75 / 255, 106 / 255, 0.60)
    readonly property color track: Qt.rgba(68 / 255, 75 / 255, 106 / 255, 0.60)
    readonly property color hover: Qt.rgba(68 / 255, 75 / 255, 106 / 255, 0.45)
    readonly property color input: Qt.rgba(16 / 255, 17 / 255, 25 / 255, 0.90)
    readonly property color userBubble: Qt.rgba(122 / 255, 162 / 255, 247 / 255, 0.13)
}
