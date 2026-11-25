import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Slimmer dropdown for the toolbar; callers set model, index and width.
ComboBox {
    id: box
    font.pixelSize: 12
    leftPadding: 6
    rightPadding: 18
    topPadding: 2
    bottomPadding: 2
    implicitHeight: 28
    Layout.preferredHeight: 28
    Layout.preferredWidth: 118
}
