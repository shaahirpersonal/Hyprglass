pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../../components"
import "../../services"

GlassPanel {
    id: panel
    panelName: "bluetooth"
    opened: PopupState.current === panelName
    onDismissed: PopupState.close(panelName)
    implicitWidth: Math.min(404, screen.width - 20)
    implicitHeight: Math.min(480, screen.height - 90)
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: !!adapter?.enabled
    property var scanning: null
    property var confirmForget: null
    property bool nearby: false
    readonly property var devices: (adapter?.devices.values ?? [])
        .filter(d => nearby ? !d.paired && !d.connected : d.paired || d.connected)
        .sort((a,b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name))
    function stopScan() {
        timeout.stop()
        if (scanning) scanning.discovering = false
        scanning = null
    }
    function scan() {
        if (!powered) return
        nearby = true
        scanning = adapter
        scanning.discovering = true
        timeout.restart()
    }
    Timer { id: timeout; interval: 30000; onTriggered: panel.stopScan() }
    onOpenedChanged: {
        confirmForget = null
        nearby = false
        if (!opened) stopScan()
    }
    onPoweredChanged: if (!powered) stopScan()
    onNearbyChanged: {
        confirmForget = null
        if (!nearby) stopScan()
    }
    body: [
        Column {
            anchors.fill: parent
            anchors.margins: Theme.inset
            spacing: 12
            Item {
                width: parent.width
                height: 36
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bluetooth"
                    font.pixelSize: 21
                    font.weight: Font.DemiBold
                }
                Row {
                    anchors.right: parent.right
                    spacing: 6
                    GlassButton {
                        enabled: !!panel.adapter && panel.adapter.state !== BluetoothAdapterState.Blocked
                        checked: panel.powered
                        text: panel.powered ? "On" : "Off"
                        onClicked: panel.adapter.enabled = !panel.powered
                    }
                    GlassButton { iconOnly: true; text: "󰅖"; onClicked: panel.dismissed() }
                }
            }
            UiText {
                width: parent.width
                color: Theme.muted
                font.pixelSize: 12
                text: !panel.adapter ? "No Bluetooth adapter found" :
                      panel.adapter.state === BluetoothAdapterState.Blocked ? "Bluetooth is blocked by hardware" :
                      !panel.powered ? "Turn on Bluetooth to manage devices" :
                      panel.scanning ? "Searching for nearby devices…" : panel.adapter.name
            }
            Row {
                width: parent.width
                enabled: panel.powered
                spacing: 6
                GlassButton { text: "Saved"; checked: !panel.nearby; onClicked: panel.nearby = false }
                GlassButton { text: "Nearby"; checked: panel.nearby; onClicked: panel.nearby = true }
                GlassButton {
                    text: panel.scanning ? "Stop scan" : "Scan"
                    onClicked: panel.scanning ? panel.stopScan() : panel.scan()
                }
            }
            ListView {
                id: list
                width: parent.width
                height: parent.height - y
                clip: true
                spacing: 7
                model: panel.powered ? panel.devices : []
                boundsBehavior: Flickable.StopAtBounds
                UiText {
                    anchors.centerIn: parent
                    visible: !list.count
                    color: Theme.muted
                    text: !panel.powered ? "Bluetooth unavailable" :
                          !panel.nearby ? "No saved devices. Scan to pair one." :
                          panel.scanning ? "Looking for devices…" : "Scan to find nearby devices"
                }
                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property var device: modelData
                    readonly property bool confirm: panel.confirmForget === device
                    readonly property bool busy: device.state === BluetoothDeviceState.Connecting ||
                                                 device.state === BluetoothDeviceState.Disconnecting
                    width: list.width
                    height: 72
                    radius: 16
                    color: Theme.card
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: controls.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        UiText { width: parent.width; text: card.device.name || card.device.address; font.weight: Font.DemiBold }
                        UiText {
                            width: parent.width
                            font.pixelSize: 12
                            color: card.confirm ? Theme.danger : card.device.connected ? Theme.accent : Theme.muted
                            text: card.confirm ? "Forget this device?" : card.device.pairing ? "Pairing…" :
                                  card.busy ? BluetoothDeviceState.toString(card.device.state) + "…" :
                                  card.device.connected ? "Connected" + (card.device.batteryAvailable ?
                                  "  •  " + Math.round(card.device.battery * 100) + "%" : "") :
                                  card.device.paired ? "Saved" : card.device.address
                        }
                    }
                    Row {
                        id: controls
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        GlassButton {
                            enabled: !card.busy
                            text: card.confirm || card.device.pairing ? "Cancel" :
                                  card.device.connected ? "Disconnect" : card.device.paired ? "Connect" : "Pair"
                            onClicked: {
                                if (card.confirm) panel.confirmForget = null
                                else if (card.device.pairing) card.device.cancelPair()
                                else if (card.device.connected) card.device.disconnect()
                                else if (card.device.paired) card.device.connect()
                                else card.device.pair()
                            }
                        }
                        GlassButton {
                            visible: card.device.paired
                            enabled: !card.busy
                            iconOnly: !card.confirm
                            text: card.confirm ? "Forget" : "󰆴"
                            destructive: true
                            onClicked: {
                                if (!card.confirm) panel.confirmForget = card.device
                                else {
                                    panel.confirmForget = null
                                    card.device.forget()
                                }
                            }
                        }
                    }
                }
            }
        }
    ]
}
