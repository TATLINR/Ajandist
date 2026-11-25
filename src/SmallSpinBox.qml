import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Slimmer number field for font, pen and eraser sizes.
SpinBox {
    id: box
    font.pixelSize: 12
    leftPadding: 4
    rightPadding: 4
    topPadding: 2
    bottomPadding: 2
    implicitHeight: 28
    Layout.preferredHeight: 28
    Layout.preferredWidth: 72
}
