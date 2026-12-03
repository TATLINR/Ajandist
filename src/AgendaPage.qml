import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: page

    // A copy of the slots lives here so typing never rebuilds the delegates.
    property var rows: backend.slotTexts

    // The largest writing size still needs a full-height row; on a short window
    // the list scrolls instead of clipping the last hours.
    readonly property int slotHeight: Math.max(win.compact ? 34 : 42,
                                               Math.ceil(win.textSize * 1.5) + 8)

    Flickable {
        id: agendaFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: slots.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: slots
            x: 10
            y: 10
            width: agendaFlick.width - 20
            spacing: 0

            Repeater {
                model: page.rows

                delegate: Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: page.slotHeight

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
                            objectName: "agendaSlot"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            text: modelData
                            color: win.textColor
                            placeholderTextColor: win.inkSoft
                            font.family: win.textFont
                            font.italic: win.textItalic
                            font.pixelSize: win.textSize
                            verticalAlignment: TextInput.AlignVCenter
                            // Hide the hint once this slot has writing; otherwise
                            // Material floats it above the row and it looks like
                            // the text does not fit.
                            placeholderText: text.length === 0 ? qsTr("Write your plan...") : ""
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

        ScrollBar.vertical: ScrollBar { }
    }
}
