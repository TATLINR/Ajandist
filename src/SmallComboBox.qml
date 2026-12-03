import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Slimmer dropdown for the toolbar; callers set model, index and width.
ComboBox {
    id: box
    font.pixelSize: 12
    leftPadding: 8
    rightPadding: 24
    topPadding: 0
    bottomPadding: 0
    implicitHeight: 28
    Layout.preferredHeight: 28
    Layout.preferredWidth: 118

    // The Material combo wraps its label in a TextField with its own padding,
    // which pushed the text against the border and clipped descenders in the
    // slim toolbar. Draw the label directly and keep it centred in the box.
    contentItem: Text {
        leftPadding: 0
        rightPadding: 0
        text: box.displayText
        font: box.font
        color: box.enabled ? box.Material.foreground : box.Material.hintTextColor
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
