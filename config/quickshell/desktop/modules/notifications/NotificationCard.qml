import QtQuick
import "../../components"

Rectangle {
    id: card
    required property var notice
    property bool compact: false
    signal dismissed()
    signal openPanel()
    MouseArea {
        anchors.fill: parent
        anchors.rightMargin: 44
        enabled: card.compact
        cursorShape: Qt.PointingHandCursor
        onClicked: card.openPanel()
    }
    implicitHeight: details.implicitHeight + 24
    radius: 14
    color: Theme.card
    Column {
        id: details
        x: 14; y: 12
        width: parent.width - 28
        spacing: 5
        UiText {
            width: parent.width - 36
            text: card.notice?.appName || "Notification"
            color: Theme.accent
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        UiText {
            width: parent.width - 36
            text: card.notice?.summary ?? ""
            font.weight: Font.DemiBold
        }
        UiText {
            width: parent.width
            text: card.notice?.body ?? ""
            visible: text.length > 0
            maximumLineCount: card.compact ? 2 : 10
            wrapMode: Text.Wrap
            color: Theme.muted
            font.pixelSize: 13
        }
        Flow {
            width: parent.width
            visible: !card.compact && actions.count > 0
            spacing: 5
            Repeater {
                id: actions
                model: card.notice?.actions ?? []
                GlassButton {
                    required property var modelData
                    text: modelData.text || "Open"
                    onClicked: modelData.invoke()
                }
            }
        }
    }
    GlassButton {
        anchors { right: parent.right; top: parent.top; margins: 6 }
        text: "󰅖"
        Accessible.name: "Dismiss notification"
        iconOnly: true
        onClicked: card.dismissed()
    }
}
