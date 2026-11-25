import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: page

    // A copy of the slots lives here so typing never rebuilds the delegates.
    property var rows: backend.slotTexts

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 2

        Repeater {
            model: page.rows

            delegate: RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                spacing: 8

                Label {
                    Layout.preferredWidth: 54
                    text: String(8 + index).padStart(2, "0") + ":00"
                    color: theme.accent
                    font.pixelSize: win.textSize - 1
                }
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: "#3a3a42"
                }
                TextField {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: modelData
                    font.family: win.textFont
                    font.italic: win.textItalic
                    font.pixelSize: win.textSize
                    placeholderText: qsTr("Write your plan...")
                    background: Rectangle { color: "transparent" }
                    onTextChanged: {
                        if (text !== modelData)
                            backend.setSlotText(index, text)
                    }
                }
            }
        }
    }
}
