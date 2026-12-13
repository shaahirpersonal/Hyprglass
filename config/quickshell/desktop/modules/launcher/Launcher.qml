pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../components"
import "../../services"
import "Arithmetic.js" as MathInput

GlassPanel {
    id: launcher
    panelName: "launcher"
    placement: "center"
    opened: PopupState.current === panelName
    onDismissed: PopupState.close(panelName)
    implicitWidth: Math.min(590, screen.width - 32)
    implicitHeight: 80 + (query ? 12 + Math.max(1, Math.min(6, results.count)) * 52 : 0)
    readonly property string query: field.text.trim()
    readonly property bool mathMode: query.startsWith("=") ||
        (/^[\d.()+*/%^×÷\s-]+$/.test(query) && /[+*/%^×÷-]/.test(query))
    readonly property string answer: mathMode ? MathInput.calculate(query) : ""
    readonly property var matches: {
        if (!query || mathMode) return []
        const term = query.toLowerCase()
        const words = term.split(/\s+/)
        const hits = []
        for (const entry of DesktopEntries.applications.values) {
            if (entry.noDisplay || !entry.name) continue
            const name = entry.name.toLowerCase()
            const search = [name, entry.genericName, entry.id, entry.keywords.join(" ")].join(" ").toLowerCase()
            if (words.every(w => search.includes(w)))
                hits.push({app: entry, rank: name === term ? 0 : name.startsWith(term) ? 1 : name.includes(term) ? 2 : 3})
        }
        return hits.sort((a,b) => a.rank - b.rank || a.app.name.localeCompare(b.app.name))
    }
    function choose(index) {
        if (mathMode && answer) Quickshell.clipboardText = answer
        else if (!mathMode && matches[index]) {
            const app = matches[index].app
            app.execute()
        } else return
        dismissed()
    }
    onOpenedChanged: if (opened) {
        field.clear()
        Qt.callLater(() => field.forceActiveFocus())
    }
    body: [
        Item {
            anchors.fill: parent
            anchors.margins: 16
            UiText {
                x: 7; height: 48
                verticalAlignment: Text.AlignVCenter
                font.family: Theme.icons
                font.pixelSize: 23
                color: Theme.accent
                text: launcher.mathMode ? "󰃬" : "󰍉"
            }
            TextInput {
                id: field
                x: 48; height: 48; width: parent.width - 102
                verticalAlignment: TextInput.AlignVCenter
                font.family: Theme.font; font.pixelSize: 21
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                selectByMouse: true; clip: true; focus: true
                maximumLength: 256
                Keys.onDownPressed: results.incrementCurrentIndex()
                Keys.onUpPressed: results.decrementCurrentIndex()
                onAccepted: launcher.choose(Math.max(0, results.currentIndex))
                onTextChanged: Qt.callLater(() => {
                    results.currentIndex = results.count ? 0 : -1
                    results.positionViewAtBeginning()
                })
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !field.text
                    text: "Search apps or calculate"
                    font.pixelSize: 20; color: Theme.muted
                }
            }
            GlassButton {
                anchors.right: parent.right; y: 8
                text: "Esc"
                onClicked: launcher.dismissed()
            }
            Rectangle {
                visible: !!launcher.query
                y: 54; width: parent.width; height: 1; color: Theme.stroke
            }
            UiText {
                visible: launcher.query !== "" && results.count === 0
                x: 12; y: 77; color: Theme.muted
                text: launcher.mathMode ? "Enter a valid expression, e.g. (24 + 6) × 3" : "No matching applications"
            }
            ListView {
                id: results
                y: 60; width: parent.width; height: Math.max(0, parent.height - y)
                clip: true; keyNavigationWraps: true
                model: launcher.mathMode ? (launcher.answer ? [{app: null}] : []) : launcher.matches
                delegate: Rectangle {
                    id: row
                    required property int index
                    required property var modelData
                    readonly property var app: modelData.app
                    width: results.width; height: 52; radius: 13
                    color: ListView.isCurrentItem ? Qt.alpha(Theme.accent, 0.18) : mouse.containsMouse ? Theme.card : "transparent"
                    IconImage {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 29
                        id: appIcon
                        source: row.app?.icon ? Quickshell.iconPath(row.app.icon, true) : ""
                        visible: status === Image.Ready
                    }
                    UiText {
                        anchors.centerIn: appIcon
                        visible: !appIcon.visible
                        text: row.app ? "󰀻" : "="
                        font.family: Theme.icons
                        font.pixelSize: 24
                        color: Theme.accent
                    }
                    UiText {
                        x: 54; width: parent.width - 175; anchors.verticalCenter: parent.verticalCenter
                        font.pixelSize: 16; font.weight: Font.Medium
                        text: row.app?.name ?? launcher.answer
                    }
                    UiText {
                        visible: results.currentIndex === row.index
                        anchors.right: parent.right; anchors.rightMargin: 15; anchors.verticalCenter: parent.verticalCenter
                        font.pixelSize: 12; color: Theme.accent
                        text: row.app ? "Open  ↵" : "Copy result  ↵"
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: launcher.choose(row.index)
                    }
                }
            }
        }
    ]
}
