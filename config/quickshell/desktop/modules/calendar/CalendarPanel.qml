pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import "../../components"
import "../../services"

GlassPanel {
    id: calendar
    panelName: "calendar"
    placement: "top"
    opened: PopupState.current === panelName
    onDismissed: PopupState.close(panelName)
    implicitWidth: 340
    implicitHeight: 378
    property date today: new Date()
    property date selected: today
    readonly property date first: new Date(selected.getFullYear(), selected.getMonth(), 1, 12)
    readonly property int offset: (first.getDay() + 6) % 7
    function moveMonth(delta) {
        const y = first.getFullYear(), m = first.getMonth() + delta
        const last = new Date(y, m + 1, 0).getDate()
        selected = new Date(y, m, Math.min(last, selected.getDate()), 12)
    }
    function reset() {
        today = new Date()
        selected = today
    }
    onOpenedChanged: if (opened) reset()
    body: [
        Item {
            anchors.fill: parent
            anchors.margins: 16
            Shortcut { sequence: "Left"; enabled: calendar.opened; onActivated: calendar.moveMonth(-1) }
            Shortcut { sequence: "Right"; enabled: calendar.opened; onActivated: calendar.moveMonth(1) }
            Shortcut { sequence: "Home"; enabled: calendar.opened; onActivated: calendar.reset() }
            UiText {
                x: 6; height: 32; verticalAlignment: Text.AlignVCenter
                font.pixelSize: 18; font.weight: Font.DemiBold
                text: Qt.formatDate(calendar.first, "MMMM yyyy")
            }
            Row {
                anchors.right: parent.right; spacing: 6
                GlassButton { text: "󰅁"; iconOnly: true; Accessible.name: "Previous month"; onClicked: calendar.moveMonth(-1) }
                GlassButton { text: "󰅂"; iconOnly: true; Accessible.name: "Next month"; onClicked: calendar.moveMonth(1) }
            }
            Row {
                y: 48
                Repeater {
                    model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                    UiText {
                        required property string modelData
                        text: modelData; width: 44; color: Theme.muted; font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Grid {
                y: 70; columns: 7
                Repeater {
                    model: 42
                    Button {
                        id: day
                        required property int index
                        readonly property date dateValue: new Date(calendar.first.getFullYear(), calendar.first.getMonth(), 1 + index - calendar.offset, 12)
                        readonly property bool current: dateValue.toDateString() === calendar.today.toDateString()
                        readonly property bool selectedDay: dateValue.toDateString() === calendar.selected.toDateString()
                        width: 44; height: 38; padding: 0
                        Accessible.name: Qt.formatDate(dateValue, "dddd, d MMMM yyyy")
                        background: Item {
                            Rectangle {
                                anchors.centerIn: parent
                                width: 34; height: 34; radius: 17
                                color: day.current ? Theme.accent : day.hovered || day.selectedDay ? Qt.alpha(Theme.accent, 0.16) : "transparent"
                                border.width: day.visualFocus || (day.selectedDay && !day.current) ? 1 : 0
                                border.color: Theme.accent
                            }
                        }
                        contentItem: UiText {
                            text: day.dateValue.getDate()
                            color: day.current ? Theme.accentText : Theme.text
                            opacity: day.current || day.dateValue.getMonth() === calendar.first.getMonth() ? 1 : 0.38
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: calendar.selected = dateValue
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }
                }
            }
            Rectangle { y: 304; width: parent.width; height: 1; color: Theme.stroke }
            UiText {
                x: 6; y: 314; height: 32; verticalAlignment: Text.AlignVCenter
                text: Qt.formatDate(calendar.selected, "dddd, d MMMM"); color: Theme.muted
            }
            GlassButton { anchors.right: parent.right; y: 314; text: "Today"; onClicked: calendar.reset() }
        }
    ]
}
