pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "../../components"
import "../../services"

Scope {
    id: center
    readonly property bool expanded: PopupState.current === "notifications"
    property bool quiet: false
    property var latest: null
    readonly property var history: Array.from(server.trackedNotifications.values).reverse()
    onExpandedChanged: if (expanded) latest = null
    onQuietChanged: if (quiet) latest = null
    onHistoryChanged: {
        if (latest && !history.includes(latest)) latest = null
        if (history.length > 100) Qt.callLater(() => {
            for (const n of center.history.slice(100)) n.dismiss()
        })
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { PopupState.toggle("notifications") }
        function close(): void { PopupState.close("notifications") }
        function isOpen(): bool { return center.expanded }
        function count(): int { return center.history.length }
        function isQuiet(): bool { return center.quiet }
        function toggleQuiet(): void { center.quiet = !center.quiet }
    }
    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        onNotification: n => {
            n.tracked = true
            if (!center.quiet && !PopupState.current) {
                center.latest = n
                timeout.interval = n.expireTimeout > 0 ? Math.min(15000, Math.max(1500, n.expireTimeout)) : 4200
                timeout.restart()
            }
        }
    }
    Timer { id: timeout; interval: 4200; onTriggered: center.latest = null }

    GlassPanel {
        id: panel
        panelName: "notifications"
        opened: center.expanded && !toast.visible
        onDismissed: PopupState.close(panelName)
        implicitWidth: Math.min(380, screen.width - 20)
        implicitHeight: Math.min(520, screen.height - 90)
        body: [
            Item {
                anchors.fill: parent
                anchors.margins: Theme.inset
                UiText {
                    anchors.verticalCenter: closeButton.verticalCenter
                    text: center.history.length ? "Notifications  ·  " + center.history.length : "Notifications"
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                }
                GlassButton {
                    id: closeButton
                    anchors.right: parent.right
                    text: "󰅖"
                    iconOnly: true
                    Accessible.name: "Close notifications"
                    onClicked: panel.dismissed()
                }
                Row {
                    y: 44; spacing: Theme.gap
                    GlassButton {
                        text: center.quiet ? "Do not disturb · On" : "Do not disturb · Off"
                        checked: center.quiet
                        onClicked: center.quiet = !center.quiet
                    }
                    GlassButton {
                        text: "Clear all"
                        enabled: center.history.length > 0
                        onClicked: center.history.slice().forEach(n => n.dismiss())
                    }
                }
                Column {
                    visible: center.history.length === 0
                    anchors.centerIn: parent
                    spacing: Theme.gap
                    UiText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: center.quiet ? "󰂛" : "󰂚"
                        font.family: Theme.icons
                        font.pixelSize: 30
                        color: Theme.accent
                    }
                    UiText { text: center.quiet ? "Notifications are silenced" : "No notifications"; color: Theme.muted }
                }
                ListView {
                    id: list
                    anchors.fill: parent
                    anchors.topMargin: 92
                    clip: true
                    spacing: Theme.gap
                    model: panel.visible ? center.history : []
                    delegate: NotificationCard {
                        required property var modelData
                        width: list.width
                        notice: modelData
                        onDismissed: notice.dismiss()
                    }
                }
            }
        ]
    }

    // A toast never acquires keyboard focus or changes the panel's layer role.
    GlassPanel {
        id: toast
        panelName: "toast"
        opened: center.latest !== null && !PopupState.current
        interactive: false
        implicitWidth: Math.min(380, screen.width - 20)
        implicitHeight: 130
        HoverHandler {
            onHoveredChanged: {
                if (hovered) timeout.stop()
                else if (center.latest) timeout.restart()
            }
        }
        body: [
            NotificationCard {
                anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
                compact: true
                onOpenPanel: PopupState.toggle("notifications")
                notice: center.latest
                onDismissed: {
                    const n = notice
                    center.latest = null
                    if (n) n.dismiss()
                }
            }
        ]
    }
}
