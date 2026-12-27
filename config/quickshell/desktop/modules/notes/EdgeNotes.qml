import QtQuick
import QtQuick.Controls.Basic
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../components"
import "../../services"

PanelWindow {
    id: notes
    anchors.left: true
    implicitWidth: 330
    implicitHeight: 238
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "desktop-notes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: editing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: PopupState.current === ""
    mask: Region { width: notes.shown ? notes.width : 4; height: notes.height }

    property bool shown: false
    property bool editing: false
    property bool ready: false
    property bool dirty: false
    property var pages: []
    property int selected: 0
    property bool switching: false
    property string problem: ""
    readonly property string folder: (Quickshell.env("XDG_STATE_HOME") ||
                                       Quickshell.env("HOME") + "/.local/state") + "/hyprglass"

    function save() {
        autosave.stop()
        if (ready && dirty) storage.setText(JSON.stringify(pages))
    }
    function selectNote(index) {
        if (!ready) return
        if (index === pages.length) {
            pages = pages.concat([""])
            dirty = true
        }
        save()
        if (index !== selected) {
            switching = true
            selected = index
            editor.text = pages[index]
            editor.cursorPosition = editor.length
            switching = false
        }
        editing = true
        editor.forceActiveFocus()
        Qt.callLater(() => tabs.positionViewAtIndex(selected, ListView.Contain))
    }
    function dismiss() {
        hide.stop()
        save()
        editing = false
        shown = false
    }
    onVisibleChanged: if (!visible && shown) dismiss()
    // Let the click that activates the editor finish before grabbing outside clicks.
    Timer { id: armGrab; interval: 90; running: notes.editing }
    HyprlandFocusGrab {
        windows: [notes]
        active: notes.editing && !armGrab.running
        onCleared: if (notes.editing) notes.dismiss()
    }
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered && notes.visible) {
                hide.stop()
                notes.shown = true
            } else if (!notes.editing) hide.restart()
        }
    }
    Timer {
        id: hide
        interval: 400
        onTriggered: if (!hover.hovered && !notes.editing) notes.dismiss()
    }

    // Keep the scratchpad outside the configuration and out of process arguments.
    Process {
        command: ["python3", Quickshell.shellPath("modules/notes/prepare.py"), notes.folder]
        running: true
        onExited: code => {
            if (code === 0) storage.path = notes.folder + "/notes.json"
            else notes.problem = "Storage unavailable"
        }
    }
    FileView {
        id: storage
        atomicWrites: true
        blockWrites: true
        onLoaded: {
            if (notes.ready) return
            try {
                const data = JSON.parse(text())
                if (!Array.isArray(data) || !data.length || !data.every(page => typeof page === "string"))
                    throw new Error("Invalid note list")
                notes.pages = data
                editor.text = data[0]
                notes.ready = true
            } catch (error) {
                notes.problem = "Invalid notes file"
            }
        }
        onLoadFailed: notes.problem = "Could not read note"
        onSaved: {
            notes.dirty = false
            notes.problem = ""
        }
        onSaveFailed: notes.problem = "Save failed"
    }
    Timer { id: autosave; interval: 350; onTriggered: notes.save() }

    Rectangle {
        id: card
        width: parent.width - 12
        height: parent.height - 2
        y: 1
        x: notes.shown ? 10 : -width - 1
        radius: Theme.radius
        color: Qt.alpha(Theme.glass, 0.86)
        border.color: Theme.stroke
        Behavior on x {
            NumberAnimation {
                duration: notes.shown ? Theme.enter : Theme.leave
                easing.type: notes.shown ? Easing.OutCubic : Easing.InCubic
            }
        }
        UiText {
            id: mark
            x: 18
            y: 15
            text: "󰎞"
            font.family: Theme.icons
            font.pixelSize: 18
            color: Theme.accent
        }
        UiText {
            anchors.left: mark.right
            anchors.leftMargin: 9
            anchors.verticalCenter: mark.verticalCenter
            text: "Notes"
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }
        GlassButton {
            id: closeButton
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 10
            iconOnly: true
            text: "󰅖"
            Accessible.name: "Close notes"
            onClicked: notes.dismiss()
        }
        UiText {
            anchors.right: closeButton.left
            anchors.rightMargin: 10
            anchors.verticalCenter: closeButton.verticalCenter
            text: notes.problem || (notes.dirty ? "Saving…" : editor.length ? "Saved" : "")
            color: notes.problem ? Theme.danger : Theme.muted
            font.pixelSize: 11
        }
        ListView {
            id: tabs
            x: 14
            y: 48
            height: 30
            width: Math.min(contentWidth, parent.width - 64)
            orientation: ListView.Horizontal
            spacing: 5
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: notes.pages.length
            delegate: GlassButton {
                required property int index
                width: 34
                height: 30
                horizontalPadding: 0
                text: String(index + 1)
                Accessible.name: "Note " + text
                checked: notes.selected === index
                onClicked: notes.selectNote(index)
            }
            WheelHandler {
                target: null
                onWheel: event => {
                    const delta = event.angleDelta.y || event.angleDelta.x
                    tabs.contentX = Math.max(0, Math.min(tabs.contentWidth - tabs.width,
                                                        tabs.contentX - Math.sign(delta) * 78))
                }
            }
        }
        GlassButton {
            anchors.left: tabs.right
            anchors.leftMargin: 5
            y: tabs.y
            width: 30
            height: 30
            iconOnly: true
            text: "+"
            Accessible.name: "Add note"
            enabled: notes.ready
            onClicked: notes.selectNote(notes.pages.length)
        }
        Rectangle {
            anchors.fill: parent
            anchors.margins: 12
            anchors.topMargin: 87
            radius: 14
            color: Theme.card
            border.color: notes.editing ? Theme.stroke : "transparent"
            ScrollView {
                anchors.fill: parent
                anchors.margins: 5
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                TextArea {
                    id: editor
                    enabled: notes.ready
                    background: null
                    padding: 9
                    placeholderText: "Jot something down…"
                    placeholderTextColor: Theme.muted
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    font.family: Theme.font
                    font.pixelSize: 14
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    onPressed: {
                        notes.editing = true
                        forceActiveFocus()
                    }
                    onTextChanged: if (notes.ready && !notes.switching) {
                        notes.pages[notes.selected] = text
                        notes.dirty = true
                        autosave.restart()
                    }
                    Keys.onEscapePressed: notes.dismiss()
                }
            }
        }
    }
}
