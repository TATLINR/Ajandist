import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Compact size control with explicit, easy-to-hit step buttons. SpinBox
// indicators proved unreliable in the narrow toolbar, so the value is changed
// through these buttons instead.
//
// The buttons only report the requested value. The owner keeps `value` bound to
// the real setting, so the number always matches the page even when the size is
// changed from elsewhere (or restored from disk).
RowLayout {
    id: stepper
    spacing: 0

    property int from: 1
    property int to: 24
    property int stepSize: 1
    property int value: 1
    signal modified(int value)

    SmallToolButton {
        objectName: "sizeMinus"
        text: "−"
        implicitWidth: 24
        Layout.preferredWidth: 24
        Layout.preferredHeight: 28
        onClicked: {
            const next = Math.max(stepper.from, stepper.value - stepper.stepSize)
            if (next !== stepper.value)
                stepper.modified(next)
        }
    }
    Label {
        objectName: "sizeValue"
        text: stepper.value
        color: "#e6ddcc"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        Layout.preferredWidth: 26
        Layout.preferredHeight: 28
    }
    SmallToolButton {
        objectName: "sizePlus"
        text: "+"
        implicitWidth: 24
        Layout.preferredWidth: 24
        Layout.preferredHeight: 28
        onClicked: {
            const next = Math.min(stepper.to, stepper.value + stepper.stepSize)
            if (next !== stepper.value)
                stepper.modified(next)
        }
    }
}
