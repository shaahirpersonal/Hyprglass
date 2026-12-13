import QtQuick
import QtQuick.Controls.Basic

Button {
    id: button
    property bool destructive: false
    property bool iconOnly: false
    readonly property color tint: destructive ? Theme.danger : Theme.accent
    implicitHeight: 32
    implicitWidth: iconOnly ? 32 : Math.min(300, contentItem.implicitWidth + 24)
    horizontalPadding: iconOnly ? 0 : 12
    padding: 0
    opacity: enabled ? 1 : 0.48
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    scale: down ? 0.95 : 1
    Behavior on scale { NumberAnimation { duration: 90 } }
    contentItem: UiText {
        text: button.text
        color: button.checked ? Theme.accentText : button.tint
        font.family: button.iconOnly ? Theme.icons : Theme.font
        font.pixelSize: button.iconOnly ? 16 : 12
        font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    background: Rectangle {
        radius: height / 2
        border.width: button.visualFocus ? 2 : 0
        border.color: button.checked ? Theme.accentText : button.tint
        color: button.checked ? button.tint : Qt.alpha(button.tint, button.hovered ? 0.23 : 0.12)
        Behavior on color { ColorAnimation { duration: Theme.fast } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
}
