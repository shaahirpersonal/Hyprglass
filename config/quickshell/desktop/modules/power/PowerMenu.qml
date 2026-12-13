pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import "../../components"
import "../../services"

GlassPanel {
    id: power
    panelName: "power"
    placement: "center"
    opened: PopupState.current === panelName
    onDismissed: PopupState.close(panelName)
    implicitWidth: 512
    implicitHeight: 218
    readonly property var options: [
        {label: "Suspend", icon: "󰤄", command: ["systemctl", "suspend"]},
        {label: "Log out", icon: "󰍃", command: ["hyprctl", "dispatch", "hl.dsp.exit()"]},
        {label: "Restart", icon: "󰜉", command: ["systemctl", "reboot"]},
        {label: "Shut down", icon: "󰐥", command: ["systemctl", "poweroff"]}
    ]
    property int pending: -1
    function perform(index) {
        if (!opened || index < 0 || index >= options.length) return
        if (index !== 0 && pending !== index) return
        dismissed()
        Quickshell.execDetached(options[index].command)
    }
    function selectAction(index) {
        if (index === 0) perform(index)
        else {
            pending = index
            cancel.forceActiveFocus(Qt.TabFocusReason)
        }
    }
    onOpenedChanged: if (opened) {
        pending = -1
        Qt.callLater(() => closeButton.forceActiveFocus())
    }
    body: [
        Item {
            anchors.fill: parent; anchors.margins: 20
            UiText {
                x: 5; height: 32; verticalAlignment: Text.AlignVCenter
                text: power.pending < 0 ? "Power" : power.options[power.pending].label + " now?"
                font.pixelSize: 21; font.weight: Font.DemiBold
            }
            GlassButton {
                id: closeButton
                anchors.right: parent.right; text: "󰅖"; iconOnly: true
                Accessible.name: "Close power menu"
                Keys.onRightPressed: if (power.pending < 0) tiles.itemAt(0).forceActiveFocus(Qt.TabFocusReason)
                Keys.onLeftPressed: if (power.pending < 0) tiles.itemAt(3).forceActiveFocus(Qt.TabFocusReason)
                onClicked: power.dismissed()
            }
            Row {
                y: 52; spacing: 12
                visible: power.pending < 0
                Repeater {
                    id: tiles
                    model: power.options
                    Button {
                        id: tile
                        required property var modelData
                        required property int index
                        width: 109; height: 120; padding: 0
                        Accessible.name: modelData.label
                        readonly property color tint: index === 3 ? Theme.danger : index === 0 ? Theme.alternate : Theme.accent
                        background: Rectangle {
                            radius: 18
                            color: Qt.alpha(tile.tint, tile.hovered || tile.visualFocus ? 0.21 : 0.09)
                            border.color: tile.tint; border.width: tile.visualFocus ? 1 : 0
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                        }
                        contentItem: Item {
                            Column {
                                anchors.centerIn: parent; spacing: 12
                                UiText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: Theme.icons; font.pixelSize: 32; color: tile.tint
                                    text: tile.modelData.icon
                                }
                                UiText { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData.label }
                            }
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        Keys.onLeftPressed: tiles.itemAt((index + 3) % 4).forceActiveFocus(Qt.TabFocusReason)
                        Keys.onRightPressed: tiles.itemAt((index + 1) % 4).forceActiveFocus(Qt.TabFocusReason)
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) click() }
                        onClicked: power.selectAction(index)
                    }
                }
            }
            Item {
                visible: power.pending >= 0
                anchors.fill: parent; anchors.topMargin: 56
                UiText {
                    x: 5; width: parent.width - 10
                    text: "Your session will end. Save any open work before continuing."
                    wrapMode: Text.WordWrap; color: Theme.muted; font.pixelSize: 15
                }
                Row {
                    anchors.right: parent.right; anchors.bottom: parent.bottom; spacing: 10
                    GlassButton {
                        id: cancel
                        text: "Cancel"
                        onClicked: {
                            const index = power.pending
                            power.pending = -1
                            tiles.itemAt(index).forceActiveFocus(Qt.TabFocusReason)
                        }
                    }
                    GlassButton {
                        text: power.options[power.pending]?.label ?? ""
                        destructive: true
                        onClicked: power.perform(power.pending)
                    }
                }
            }
        }
    ]
}
