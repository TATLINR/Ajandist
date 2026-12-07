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
                        TextEdit {
                            id: slotEdit
                            objectName: "agendaSlot"
                            // Lets the color palette store this slot's rich text
                            // back into the right row.
                            property int slotIndex: index
                            property bool loading: false

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            textFormat: TextEdit.RichText
                            wrapMode: TextEdit.NoWrap
                            clip: true
                            selectByMouse: true
                            persistentSelection: true
                            verticalAlignment: Text.AlignVCenter
                            color: win.textColor
                            selectedTextColor: "#f5efe6"
                            selectionColor: theme.accent
                            font.family: win.textFont
                            font.italic: win.textItalic
                            font.pixelSize: win.textSize
                            leftPadding: 0
                            rightPadding: 0
                            topPadding: 0
                            bottomPadding: 0
                            Keys.onReturnPressed: function(event) { event.accepted = true }
                            Keys.onEnterPressed: function(event) { event.accepted = true }
                            Keys.onTabPressed: function(event) {
                                event.accepted = true
                                const back = event.modifiers & Qt.ShiftModifier
                                const next = slotEdit.nextItemInFocusChain(!back)
                                if (next)
                                    next.forceActiveFocus()
                            }

                            function loadSlot() {
                                loading = true
                                backend.applySlotText(slotIndex, textDocument)
                                loading = false
                            }
                            Component.onCompleted: loadSlot()
                            onTextChanged: {
                                if (!loading)
                                    backend.storeSlotText(slotIndex, textDocument)
                            }
                            onSelectedTextChanged: {
                                if (selectedText.length > 0) {
                                    win.activeNoteEdit = slotEdit
                                    win.rememberNoteSelection(slotEdit, selectionStart,
                                                              selectionEnd, selectedText)
                                }
                            }
                            onCursorPositionChanged: {
                                if (selectedText.length === 0
                                    && win.colorSelTarget === slotEdit)
                                    win.clearNoteSelection()
                            }
                            onActiveFocusChanged: {
                                if (activeFocus)
                                    win.activeNoteEdit = slotEdit
                            }

                            Label {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: slotEdit.text.length === 0
                                text: qsTr("Write your plan...")
                                color: win.inkSoft
                                font.family: slotEdit.font.family
                                font.italic: slotEdit.font.italic
                                font.pixelSize: slotEdit.font.pixelSize
                                elide: Text.ElideRight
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
