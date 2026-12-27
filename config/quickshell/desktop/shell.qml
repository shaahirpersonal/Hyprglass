import QtQuick
import Quickshell.Wayland
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Hyprland
import "services"
import "modules/notifications"
import "modules/launcher"
import "modules/calendar"
import "modules/power"
import "modules/network"
import "modules/bluetooth"
import "modules/osd"
import "modules/notes"

ShellRoot {
    NotificationCenter {}
    Launcher {}
    CalendarPanel {}
    PowerMenu {}
    NetworkPanel {}
    BluetoothPanel {}
    EdgeOsd {}
    EdgeNotes {}

    // Coalesce charger events without a polling loop or an extra daemon.
    Connections {
        target: UPower
        function onOnBatteryChanged() { updatePower.restart() }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && UPower.onBattery) updatePower.restart()
        }
    }
    Timer {
        id: updatePower
        interval: 350
        running: true
        onTriggered: Quickshell.execDetached(["hyprctl", "eval",
            "require('modules.animations')(" + (UPower.onBattery ? "true" : "false") + ")"])
    }

    // Give exposed wallpaper a normal cursor when leaving an app or a picker.
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "desktop-cursor"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            HoverHandler { cursorShape: Qt.ArrowCursor }
        }
    }
    IpcHandler {
        target: "desktop"
        function toggle(name: string): void {
            if (["launcher", "calendar", "power", "network", "bluetooth"].includes(name)) PopupState.toggle(name)
        }
        function close(): void { PopupState.current = "" }
        function active(): string { return PopupState.current }
    }
}
