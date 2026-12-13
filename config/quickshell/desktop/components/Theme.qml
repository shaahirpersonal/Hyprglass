pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme
    readonly property string font: "Inter"
    readonly property string icons: "JetBrainsMono Nerd Font"
    readonly property int radius: 22
    readonly property int inset: 16
    readonly property int gap: 8
    readonly property int fast: 140
    readonly property int enter: 265
    readonly property int leave: 155
    property var palette: ({
        surface_container: "#211f21", on_surface: "#e7e1e3", on_surface_variant: "#cdc4cb",
        primary: "#d5c0d9", on_primary: "#3a2b3e", tertiary: "#c5caa4", error: "#ffb4ab"
    })
    readonly property color glass: Qt.alpha(palette.surface_container, 0.70)
    readonly property color stroke: Qt.alpha(palette.primary, 0.28)
    readonly property color card: Qt.alpha(palette.primary, 0.085)
    readonly property color text: palette.on_surface
    readonly property color muted: palette.on_surface_variant
    readonly property color accent: palette.primary
    readonly property color accentText: palette.on_primary
    readonly property color alternate: palette.tertiary
    readonly property color danger: palette.error
    FileView {
        id: source
        path: Quickshell.env("HOME") + "/.config/hypr/theme/palette.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const p = JSON.parse(text())
                for (const key of ["surface_container", "on_surface", "on_surface_variant",
                                   "primary", "on_primary", "tertiary", "error"]) {
                    if (!/^#[0-9a-f]{6}$/i.test(p[key])) throw new Error(key)
                }
                theme.palette = p
            } catch (error) {
                console.warn("Keeping last valid desktop palette", error)
            }
        }
    }
}
