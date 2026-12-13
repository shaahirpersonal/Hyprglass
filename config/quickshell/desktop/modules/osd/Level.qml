import QtQuick
import "../../components"

Rectangle {
    id: track
    required property int level
    required property string icon
    property int minimum: 0
    property bool muted: false
    readonly property bool dragging: input.pressed
    signal change(int value)
    signal toggle()
    readonly property color tint: level > 100 ? "#ffbb58" : Theme.accent
    readonly property bool showNumber: input.containsMouse || input.pressed
    width: 32; height: 142; radius: 16
    color: Qt.alpha(Theme.text, 0.10)
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.Slider
    Accessible.description: level + "%"
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width; radius: width / 2
        height: width + (parent.height - width) * Math.min(100, track.level) / 100
        color: track.muted ? Theme.muted : track.tint
        Behavior on height { enabled: !track.dragging; NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
        UiText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 2; width: 28; height: 28
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: track.showNumber ? track.level : track.icon
            font.family: track.showNumber ? Theme.font : Theme.icons
            font.pixelSize: track.showNumber ? 12 : 17
            font.weight: Font.DemiBold
            color: Theme.accentText
        }
    }
    MouseArea {
        id: input
        anchors.fill: parent; hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        function apply(y) {
            const ratio = (height - width / 2 - y) / (height - width)
            track.change(Math.max(track.minimum, Math.min(100, Math.round(100 * ratio))))
        }
        onPressed: event => {
            if (event.button === Qt.RightButton) track.toggle()
            else apply(event.y)
        }
        onPositionChanged: event => { if (pressedButtons & Qt.LeftButton) apply(event.y) }
        onWheel: event => {
            if (event.angleDelta.y !== 0) track.change(Math.max(track.minimum, Math.min(100, track.level + (event.angleDelta.y > 0 ? 5 : -5))))
        }
    }
}
