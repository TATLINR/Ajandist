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
        anchors.margins: 10
        spacing: 0

        Repeater {
            model: page.rows

            delegate: Item {
                Layout.fillWidth: true
                Layout.preferredHeight: win.compact ? 34 : 42

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        Layout.preferredWidth: win.compact ? 44 : 54
                        text: String(8 + index).padStart(2, "0") + ":00"
                        color: win.inkSoft
                        font.family: "Noto Serif, Liberation Serif"
                        font.pixelSize: win.textSize - 1
                    }
                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: win.rule
                    }
                    TextField {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: modelData
                        color: win.textColor
                        placeholderTextColor: win.inkSoft
                        font.family: win.textFont
                        font.italic: win.textItalic
                        font.pixelSize: win.textSize
                        verticalAlignment: TextInput.AlignVCenter
                        placeholderText: qsTr("Write your plan...")
                        background: Rectangle { color: "transparent" }
                        onTextChanged: {
                            if (text !== modelData)
                                backend.setSlotText(index, text)
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: win.rule
                    opacity: 0.6
                }
            }
        }
    }
}
