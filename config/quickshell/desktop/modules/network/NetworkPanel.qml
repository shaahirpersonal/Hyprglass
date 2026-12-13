pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import "../../components"
import "../../services"

GlassPanel {
    id: wifi
    panelName: "network"
    opened: PopupState.current === panelName
    onDismissed: PopupState.close(panelName)
    implicitWidth: Math.min(404, screen.width - 20)
    implicitHeight: Math.min(540, screen.height - 90)
    property var info: ({enabled:false, hardware:true, nearby:[], saved:[], device:"", ip:""})
    property bool saved: false
    property var selected: null
    property bool forgetting: false
    property string message: ""
    property string operation: ""
    property string request: ""
    readonly property bool busy: operation !== "" && operation !== "read"
    readonly property var rows: saved ? info.saved : info.nearby
    readonly property bool needsPassword: !!selected && !selected.uuid && ["WPA","WPA2","WPA3"].includes(selected.security)
    readonly property bool advanced: !!selected && !selected.uuid && !needsPassword && selected.security !== "Open"
    function back() {
        selected = null
        forgetting = false
        password.clear()
    }
    function run(op) {
        if (worker.running) return
        if (op !== "read") message = ""
        operation = op
        const req = {op:op}
        if (selected && ["join","activate","forget"].includes(op)) {
            req.uuid = selected.uuid
            if (op === "join") {
                req.path = selected.path
                req.name = selected.name
                req.security = selected.security
                req.password = password.text
            }
        }
        request = JSON.stringify(req)
        worker.running = true
    }
    function settings() {
        dismissed()
        Quickshell.execDetached(["nm-connection-editor"])
    }
    function connectSelected() {
        if (busy || !selected || !info.enabled) return
        if (advanced) settings()
        else if (selected.connected) run("disconnect")
        else if (selected.uuid) run("activate")
        else if (needsPassword && !password.text) password.forceActiveFocus()
        else run("join")
    }
    onOpenedChanged: {
        back()
        if (opened) {
            saved = false
            message = ""
            run("read")
        }
    }
    Process {
        id: worker
        command: ["/usr/bin/python3", Quickshell.shellPath("modules/network/wifi.py")]
        stdinEnabled: true
        onStarted: {
            write(wifi.request + "\n")
            wifi.request = ""
            password.clear()
        }
        stdout: SplitParser {
            onRead: line => {
                const result = JSON.parse(line)
                if (result.error) wifi.message = result.error
                else if (result.done) {
                    wifi.back()
                    refresh.interval = result.done === "scan" ? 1800 : 350
                    refresh.restart()
                } else {
                    wifi.info = result
                    if (wifi.selected && !wifi.forgetting) {
                        const item = wifi.rows.find(n => wifi.saved ? n.uuid === wifi.selected.uuid : n.path === wifi.selected.path)
                        if (item) wifi.selected = item
                    }
                }
            }
        }
        onExited: code => {
            wifi.operation = ""
            wifi.request = ""
            if (code !== 0) wifi.message = "Network service unavailable. Try Advanced."
        }
    }
    Timer { id: refresh; onTriggered: if (wifi.opened) wifi.run("read") }
    Timer { interval: 8000; repeat: true; running: wifi.opened && !wifi.selected; onTriggered: wifi.run("read") }
    body: [
        Item {
            anchors.fill: parent; anchors.margins: 16
            UiText {
                x: 4; height: 32; verticalAlignment: Text.AlignVCenter
                text: "Wi-Fi"; font.pixelSize: 20; font.weight: Font.DemiBold
            }
            Row {
                anchors.right: parent.right; spacing: 8
                GlassButton {
                    text: wifi.info.enabled ? "On" : "Off"
                    checked: wifi.info.enabled
                    enabled: wifi.info.hardware && !worker.running
                    onClicked: wifi.run(wifi.info.enabled ? "off" : "on")
                }
                GlassButton { iconOnly: true; text: "󰅖"; Accessible.name: "Close Wi-Fi"; onClicked: wifi.dismissed() }
            }
            Row {
                y: 48; spacing: 6; visible: !wifi.selected
                GlassButton { text: "Nearby"; checked: !wifi.saved; onClicked: wifi.saved = false }
                GlassButton { text: "Saved  " + wifi.info.saved.length; checked: wifi.saved; onClicked: wifi.saved = true }
            }
            GlassButton {
                anchors.right: parent.right; y: 48; visible: !wifi.selected
                text: refresh.running || wifi.operation === "scan" ? "Scanning…" : "Refresh"
                enabled: !worker.running && !refresh.running && wifi.info.enabled
                onClicked: { wifi.saved = false; wifi.run("scan") }
            }
            ListView {
                id: list
                visible: !wifi.selected
                anchors { fill: parent; topMargin: 96; bottomMargin: 96 }
                clip: true; spacing: 6
                model: wifi.saved || wifi.info.enabled ? wifi.rows : []
                onModelChanged: if (!wifi.opened) positionViewAtBeginning()
                delegate: Button {
                    id: row
                    required property var modelData
                    width: list.width; height: 62; padding: 0
                    enabled: !wifi.busy
                    Accessible.name: modelData.name
                    background: Rectangle {
                        radius: 14
                        color: row.hovered || row.visualFocus || row.modelData.connected ? Qt.alpha(Theme.accent, 0.18) : Theme.card
                    }
                    contentItem: Item {
                        UiText {
                            x: 14; anchors.verticalCenter: parent.verticalCenter
                            font.family: Theme.icons; font.pixelSize: 20; color: Theme.accent
                            text: row.modelData.signal === undefined ? "󰈙" : ["󰤟","󰤢","󰤥","󰤨"][Math.min(3,Math.floor(row.modelData.signal / 25))]
                        }
                        Column {
                            x: 50; width: parent.width - 90; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                            UiText { width: parent.width; text: row.modelData.name; font.weight: Font.DemiBold }
                            UiText {
                                width: parent.width; color: Theme.muted; font.pixelSize: 12
                                text: (row.modelData.connected ? "Connected  ·  " : "") +
                                      (row.modelData.signal === undefined ? row.modelData.profile : row.modelData.signal + "%  ·  " + row.modelData.security + (row.modelData.uuid ? "  ·  Saved" : ""))
                            }
                        }
                        UiText { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: "›"; font.pixelSize: 21 }
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: {
                        wifi.selected = modelData
                        wifi.message = ""
                        if (wifi.needsPassword) password.forceActiveFocus()
                    }
                }
                UiText {
                    anchors.centerIn: parent; visible: !list.count
                    text: wifi.saved ? "No saved networks" : !wifi.info.hardware ? "Wi-Fi is blocked by hardware" :
                        !wifi.info.enabled ? "Wi-Fi is off" : "No networks found. Try Refresh."
                    color: Theme.muted
                }
            }
            Column {
                y: 52; width: parent.width; spacing: 14; visible: !!wifi.selected
                GlassButton { text: "‹  Back"; onClicked: wifi.back() }
                UiText {
                    width: parent.width; font.pixelSize: 18; font.weight: Font.DemiBold
                    text: wifi.selected?.name ?? ""
                }
                UiText {
                    width: parent.width; color: Theme.muted
                    text: wifi.selected?.connected ? "Connected  ·  " + (wifi.info.ip || wifi.info.device)
                        : wifi.selected?.profile || wifi.selected?.security || ""
                }
                TextField {
                    id: password
                    visible: wifi.needsPassword && !wifi.forgetting
                    width: parent.width; height: 44; padding: 12
                    placeholderText: "Wi-Fi password"; placeholderTextColor: Theme.muted
                    font.family: Theme.font; font.pixelSize: 14; color: Theme.text
                    echoMode: TextInput.Password; passwordMaskDelay: 0
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                    background: Rectangle { radius: 12; color: Theme.card; border.color: password.activeFocus ? Theme.accent : Theme.stroke }
                    onAccepted: wifi.connectSelected()
                }
                UiText {
                    visible: wifi.forgetting; width: parent.width; wrapMode: Text.Wrap
                    text: "Forget this saved connection and its password?"
                }
                Row {
                    spacing: 8; enabled: !worker.running
                    GlassButton {
                        text: wifi.forgetting ? "Cancel" : wifi.advanced ? "Advanced settings" : wifi.selected?.connected ? "Disconnect" : "Connect"
                        enabled: wifi.forgetting || wifi.info.enabled
                        onClicked: if (wifi.forgetting) wifi.forgetting = false; else wifi.connectSelected()
                    }
                    GlassButton {
                        visible: !!wifi.selected?.uuid
                        text: wifi.forgetting ? "Confirm forget" : "Forget"
                        destructive: true
                        onClicked: if (wifi.forgetting) wifi.run("forget"); else wifi.forgetting = true
                    }
                }
            }
            UiText {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 43
                width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3
                color: wifi.message ? Theme.danger : Theme.muted; font.pixelSize: 12
                text: wifi.message || (wifi.busy ? "Updating Wi-Fi…" : "")
            }
            UiText {
                anchors.bottom: parent.bottom; height: 32; verticalAlignment: Text.AlignVCenter; width: parent.width - 110
                text: wifi.info.ip || wifi.info.device; color: Theme.muted; font.pixelSize: 12
            }
            GlassButton { anchors.right: parent.right; anchors.bottom: parent.bottom; text: "Advanced"; onClicked: wifi.settings() }
        }
    ]
}
