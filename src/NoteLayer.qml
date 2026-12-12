import QtQuick
import QtQuick.Controls

// Note cards of the open day. Click a card to select it and write on it;
// its toolbar picks the paper and what holds it. Drag to move (by the top
// edge while writing), pull a corner to resize. Stickers and pictures sit
// above the cards, so they can decorate them.
Item {
    id: noteLayer

    readonly property var styles: ["lined", "spiral", "kraft", "grid"]
    readonly property var decos: ["none", "pin", "clip", "tape", "star", "bow"]
    readonly property var styleNames: [qsTr("Lined"), qsTr("Spiral"), qsTr("Kraft"), qsTr("Squared")]
    readonly property var decoNames: [qsTr("Nothing on top"), qsTr("Pin"), qsTr("Clip"), qsTr("Tape"),
                                      qsTr("Stars"), qsTr("Bow")]

    FontMetrics {
        id: handMetrics
        font.family: "Caveat"
        font.pixelSize: 100
        readonly property real ratio: lineSpacing / 100
        // Baseline within a line, as a fraction of the pixel size.
        readonly property real baseline: (leading / 2 + ascent) / 100
    }

    Repeater {
        model: backend.notes
        delegate: PageObject {
            id: card
            required property var modelData
            required property int index
            objectName: "noteCard"
            kind: "note"
            objectIndex: index
            pageLayer: noteLayer
            readonly property var note: modelData
            readonly property int noteIndex: index
            xFraction: modelData.x
            yFraction: modelData.y
            liveWidth: modelData.w * noteLayer.width
            aspect: paper.ratio
            minimumWidth: noteLayer.width * 0.15
            maximumWidth: noteLayer.width * 0.9
            liveRotation: ((index * 29) % 7) - 3
            editing: editor.activeFocus
            removeTip: qsTr("Remove note")
            onMoved: (x, y) => backend.moveNote(index, x, y)
            onResized: width => backend.resizeNote(index, width / noteLayer.width)
            onRemoveRequested: backend.removeNote(index)
            onTapped: (x, y) => {
                editor.forceActiveFocus()
                editor.cursorPosition = editor.positionAt(x - editor.x, y - editor.y)
            }
            onSelectedChanged: if (!selected) editor.focus = false

            tools: Row {
                spacing: 2
                Repeater {
                    model: card.note.style === "picture" ? [] : noteLayer.styles
                    delegate: ToolbarButton {
                        tip: noteLayer.styleNames[index]
                        checked: card.note.style === modelData
                        onClicked: backend.setNoteLook(card.noteIndex, modelData, card.note.deco)
                        contentItem: Item {
                            NotePaper {
                                anchors.centerIn: parent
                                width: 18
                                height: 15
                                style: modelData
                            }
                        }
                    }
                }
                Rectangle {
                    visible: card.note.style !== "picture"
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 20
                    color: Qt.rgba(1, 1, 1, 0.14)
                }
                Repeater {
                    model: noteLayer.decos
                    delegate: ToolbarButton {
                        tip: noteLayer.decoNames[index]
                        checked: card.note.deco === modelData
                        onClicked: backend.setNoteLook(card.noteIndex, card.note.style, modelData)
                        // A close-up of the card's top edge around where the
                        // holder sits, so even a pin is big enough to tell.
                        contentItem: Item {
                            clip: true
                            readonly property real focusX: ({ star: 0.8, bow: 0.12 })[modelData] ?? 0.5
                            NotePaper {
                                x: parent.width / 2 - width * parent.focusX
                                y: 11
                                width: 64
                                height: 52
                                style: card.note.style === "picture" ? "lined" : card.note.style
                                deco: modelData
                            }
                        }
                    }
                }
            }

            NotePaper {
                id: paper
                anchors.fill: parent
                style: card.note.style
                deco: card.note.deco
                imageSource: card.note.image ? backend.dataUrl + card.note.image : ""
            }

            TextEdit {
                id: editor
                objectName: "noteEditor"
                x: paper.writeLeft
                // The first line's baseline sits on the first ruled line.
                y: paper.style === "picture" ? paper.writeTop
                   : paper.firstRule - handMetrics.baseline * font.pixelSize
                width: card.width - paper.writeLeft - paper.writeRight
                height: card.height - y - paper.writeBottom
                clip: true
                text: card.note.text
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: "#2f2a23"
                selectionColor: Qt.alpha(theme.accent, 0.35)
                selectedTextColor: "#2f2a23"
                font.family: "Caveat"
                // TextEdit has no fixed line height: size the font so its
                // own line spacing lands on the ruled lines.
                font.pixelSize: paper.lineGap / handMetrics.ratio
                enabled: !win.drawMode
                activeFocusOnPress: false
                Keys.onEscapePressed: focus = false
                onTextChanged: {
                    if (activeFocus)
                        backend.setNoteText(card.noteIndex, text)
                }

                Text {
                    visible: editor.text === "" && !editor.activeFocus
                    text: card.selected ? qsTr("Click to write") : ""
                    color: Qt.rgba(0.18, 0.16, 0.14, 0.4)
                    font: editor.font
                }
            }

            // While writing, the top edge still moves the card.
            MouseArea {
                enabled: card.editing
                visible: enabled
                y: -card.width * 0.06
                width: card.width
                height: card.width * 0.06 + paper.lineGap * 0.8
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: card
                onReleased: {
                    if (drag.active)
                        backend.moveNote(card.noteIndex, (card.x + card.width / 2) / noteLayer.width,
                                         (card.y + card.height / 2) / noteLayer.height)
                }
            }
        }
    }
}
