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

    // On today's page the current hour gets a quiet highlight.
    property int nowHour: new Date().getHours()
    readonly property bool isToday: backend.date === Qt.formatDate(new Date(), "yyyy-MM-dd")
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: page.nowHour = new Date().getHours()
    }

    Flickable {
        id: agendaFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: slots.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: slots
            x: 0
            y: 4
            width: agendaFlick.width - 8
            spacing: 0

            Repeater {
                model: page.rows

                delegate: Item {
                    id: row
                    Layout.fillWidth: true
                    Layout.preferredHeight: page.slotHeight
                    readonly property bool current: page.isToday && page.nowHour === 8 + index

                    Rectangle {
                        anchors.fill: parent
                        anchors.bottomMargin: 1
                        radius: 6
                        color: rowHover.hovered ? Qt.rgba(0.5, 0.4, 0.3, win.darkPage ? 0.10 : 0.06)
                             : "transparent"
                    }
                    HoverHandler { id: rowHover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        spacing: 10

                        Text {
                            Layout.preferredWidth: win.compact ? 42 : 50
                            text: String(8 + index).padStart(2, "0") + ":00"
                            color: row.current ? win.ink : win.inkSoft
                            font.family: ui.font
                            font.pixelSize: Math.max(11, win.textSize - 3)
                            font.weight: row.current ? Font.Bold : Font.Medium
                            font.features: { "tnum": 1 }
                        }
                        Rectangle {
                            Layout.preferredWidth: row.current ? 2 : 1
                            Layout.fillHeight: true
                            Layout.topMargin: 8
                            Layout.bottomMargin: 8
                            radius: 1.5
                            color: row.current ? theme.accent : win.rule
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
                            selectedTextColor: theme.accentForeground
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
                                opacity: rowHover.hovered || slotEdit.activeFocus ? 0.75 : 0.0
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
                        anchors.leftMargin: win.compact ? 52 : 62
                        height: 1
                        color: win.rule
                        opacity: 0.8
                    }
                }
            }
        }

        ScrollBar.vertical: ScrollBar { }
    }
}
