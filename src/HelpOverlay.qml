import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    visible: win.helpVisible
    anchors.fill: parent

    Rectangle {
        anchors.fill: parent
        color: "#aa000000"
        MouseArea { anchors.fill: parent; onClicked: win.helpVisible = false }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 40)
        height: 420
        radius: Math.min(8, theme.radius)
        color: "#202026"
        border.color: "#3a3a42"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 6

            Label {
                text: qsTr("Shortcuts")
                font.pixelSize: 20
                font.bold: true
                Layout.bottomMargin: 8
            }
            Label { text: qsTr("Ctrl+D — toggle drawing") }
            Label { text: qsTr("Ctrl+E — toggle eraser") }
            Label { text: qsTr("Ctrl+Z / Ctrl+Shift+Z — undo / redo a stroke") }
            Label { text: qsTr("Ctrl+Left / Ctrl+Right — previous / next day") }
            Label { text: qsTr("Ctrl+T — today") }
            Label { text: qsTr("Ctrl+Home — cover page") }
            Label { text: qsTr("Ctrl+N — new reminder") }
            Label { text: qsTr("F1 — help") }
            Label { text: qsTr("Ctrl+Q — quit") }
            Item { Layout.fillHeight: true }
            Label {
                text: qsTr("Everything saves automatically on this page.")
                color: "#9a9aa4"
                wrapMode: Text.Wrap
            }
            Button {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Close")
                onClicked: win.helpVisible = false
            }
        }
    }
}
