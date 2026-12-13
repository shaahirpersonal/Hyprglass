import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import "../../components"
import "../../services"

PanelWindow {
    id: osd
    // Only a four-pixel strip receives pointer events while retracted.
    anchors.right: true
    implicitWidth: 68
    implicitHeight: 318
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "desktop-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: PopupState.current === ""
    property bool shown: false
    property int light: 0
    property int queuedLight: -1
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var sound: sink?.audio ?? null
    readonly property bool held: volume.dragging || brightness.dragging
    onVisibleChanged: if (!visible) shown = false
    mask: Region { x: osd.shown ? 0 : 64; width: osd.shown ? 68 : 4; height: 318 }

    PwObjectTracker { objects: osd.sink ? [osd.sink] : [] }
    function reveal() {
        if (!visible) return
        shown = true
        if (!writer.running && queuedLight < 0) reader.running = true
        hide.interval = 1750
        hide.restart()
    }
    IpcHandler {
        target: "osd"
        function revealLevels(): void { osd.reveal() }
        function isOpen(): bool { return osd.shown }
    }
    Timer {
        id: hide
        onTriggered: if (!hover.hovered && !osd.held) osd.shown = false
    }
    onHeldChanged: if (!held && !hover.hovered) { hide.interval = 450; hide.restart() }
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) osd.reveal()
            else { hide.interval = 380; hide.restart() }
        }
    }
    Process {
        id: reader
        command: ["brightnessctl", "-c", "backlight", "-m", "-e4"]
        stdout: SplitParser {
            onRead: line => {
                const pct = parseInt(line.split(",")[3])
                if (!isNaN(pct) && !writer.running && osd.queuedLight < 0) osd.light = pct
            }
        }
    }
    // Coalesce drag events and always commit the final level.
    Timer {
        id: flush
        interval: 40
        onTriggered: {
            if (writer.running || osd.queuedLight < 0) return
            writer.command = ["brightnessctl", "-q", "-c", "backlight", "-e4", "-n2", "set", osd.queuedLight + "%"]
            osd.queuedLight = -1
            writer.running = true
        }
    }
    Process {
        id: writer
        onExited: code => {
            if (osd.queuedLight >= 0) flush.restart()
            else if (code !== 0) reader.running = true
        }
    }
    Rectangle {
        x: osd.shown ? 4 : 70; y: 1
        Behavior on x { NumberAnimation { duration: osd.shown ? Theme.enter : Theme.leave; easing.type: Easing.OutCubic } }
        width: 52; height: 316; radius: 26
        color: Theme.glass; border.color: Theme.stroke
        Column {
            anchors.centerIn: parent; spacing: 12
            Level {
                id: volume
                Accessible.name: "Volume"
                enabled: !!osd.sound
                muted: osd.sound?.muted ?? false
                level: Math.round((osd.sound?.volume ?? 0) * 100)
                icon: muted || level === 0 ? "󰝟" : level < 50 ? "󰖀" : "󰕾"
                onChange: value => {
                    if (!osd.sound) return
                    osd.sound.volume = value / 100
                    if (value > 0) osd.sound.muted = false
                }
                onToggle: if (osd.sound) osd.sound.muted = !osd.sound.muted
            }
            Level {
                id: brightness
                Accessible.name: "Brightness"
                level: osd.light
                minimum: 5
                icon: "󰃠"
                onChange: value => {
                    osd.light = value
                    osd.queuedLight = value
                    if (!flush.running) flush.start()
                }
            }
        }
    }
}
