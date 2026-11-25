import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One compact icon/text button shared by the toolbar, date picker and drawer.
ToolButton {
    id: button
    padding: 2
    leftPadding: 4
    rightPadding: 4
    topPadding: 1
    bottomPadding: 1
    font.pixelSize: 12
    implicitHeight: 26
    implicitWidth: text.length > 4 ? 62 : text.length > 1 ? 46 : 26
    Layout.preferredHeight: 26
    Layout.preferredWidth: implicitWidth
    focusPolicy: Qt.NoFocus
}
