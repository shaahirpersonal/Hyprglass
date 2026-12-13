import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: panel
    required property string panelName
    required property bool opened
    property bool interactive: true
    // right, top and center share focus handling and use different entrance motions.
    property string placement: "right"
    property alias body: surface.data
    signal dismissed()
    property real progress: 0
    property bool ready: false
    visible: opened || progress > 0
    implicitWidth: 380
    implicitHeight: 480
    color: "transparent"
    anchors.top: placement !== "center"
    anchors.right: placement === "right"
    margins.top: anchors.top ? 10 : 0
    margins.right: anchors.right ? 10 : 0
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "desktop-" + panelName
    WlrLayershell.keyboardFocus: opened && interactive ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HyprlandFocusGrab {
        windows: [panel]
        active: panel.opened && panel.interactive && panel.visible && panel.ready
        onCleared: if (panel.opened && panel.interactive) panel.dismissed()
    }
    function animate() {
        motion.stop()
        motion.to = opened ? 1 : 0
        motion.duration = opened ? Theme.enter : Theme.leave
        motion.easing.type = opened ? Easing.OutCubic : Easing.InCubic
        motion.start()
    }
    Component.onCompleted: {
        ready = true
        if (opened) animate()
    }
    onOpenedChanged: if (ready) animate()
    NumberAnimation { id: motion; target: panel; property: "progress" }
    Rectangle {
        id: surface
        width: parent.width
        height: parent.height
        radius: Theme.radius
        color: Theme.glass
        border.color: Theme.stroke
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        opacity: Math.min(1, panel.progress * 2)
        enabled: panel.opened
        focus: true
        Shortcut {
            sequence: "Escape"
            enabled: panel.opened && panel.interactive
            onActivated: panel.dismissed()
        }
        x: panel.placement === "right" ? width * (1 - panel.progress) : 0
        y: panel.placement === "top" ? -24 * (1 - panel.progress) : 0
        scale: panel.placement === "center" ? 0.90 + 0.10 * panel.progress + 0.035 * Math.sin(Math.PI * panel.progress) : 1
    }
}
