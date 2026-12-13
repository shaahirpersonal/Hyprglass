import QtQuick

Text {
    color: Theme.text
    font.family: Theme.font
    font.pixelSize: 14
    textFormat: Text.PlainText
    elide: Text.ElideRight
    Behavior on color { ColorAnimation { duration: Theme.fast } }
}
