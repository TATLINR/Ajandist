import QtQuick
import QtQuick.Controls

// Note cards and freeform text boxes of the open day. Click a card to select
// it and write on it; its toolbar picks the paper and what holds it. Drag to
// move (by the top edge while writing), pull a corner to resize.
Item {
    id: noteLayer

    property int pendingFocusIndex: -1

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
            objectName: card.isText ? "textBox" : "noteCard"
            kind: "note"
            objectIndex: index
            pageLayer: noteLayer
            readonly property var note: modelData
            readonly property int noteIndex: index
            readonly property bool isText: modelData.style === "text"
            xFraction: modelData.x
            yFraction: modelData.y
            liveWidth: modelData.w * noteLayer.width
            aspect: card.isText
                    ? Math.max(40, editor.contentHeight + 16) / Math.max(1, card.liveWidth)
                    : paper.ratio
            minimumWidth: card.isText ? noteLayer.width * 0.08 : noteLayer.width * 0.15
            maximumWidth: card.isText ? noteLayer.width * 0.95 : noteLayer.width * 0.90
            rotatable: true
            liveRotation: modelData.r !== undefined ? modelData.r
                        : (card.isText ? 0 : ((index * 29) % 7) - 3)
            editing: editor.activeFocus
            removeTip: qsTr("Remove note")
            onMoved: (x, y) => {
                const idx = index
                const needsFront = idx < backend.notes.length - 1
                backend.moveNote(idx, x, y)
                if (needsFront)
                    win.bringNoteFront(idx)
            }
            onResized: width => backend.resizeNote(index, width / noteLayer.width)
            onRotated: angle => backend.rotateNote(index, angle)
            onRemoveRequested: backend.removeNote(index)
            onTapped: (x, y) => {
                if (index < backend.notes.length - 1) {
                    noteLayer.pendingFocusIndex = backend.notes.length - 1
                    win.bringNoteFront(index)
                    return
                }
                editor.forceActiveFocus()
                editor.cursorPosition = editor.positionAt(x - editor.x, y - editor.y)
            }
            onSelectedChanged: if (!selected) editor.focus = false
            Component.onCompleted: {
                if (noteLayer.pendingFocusIndex === index) {
                    noteLayer.pendingFocusIndex = -1
                    editor.forceActiveFocus()
                }
            }

            tools: card.isText ? null : cardTools

            Component {
                id: cardTools
                Row {
                    spacing: 2
                    Repeater {
                        model: card.note.style === "picture" ? [] : noteLayer.styles
                        delegate: ToolbarButton {
                            objectName: "noteStyle_" + modelData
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
                            objectName: "noteDeco_" + modelData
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
                    Rectangle {
                        visible: backend.notes.length > 1 && card.noteIndex < backend.notes.length - 1
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 20
                        color: Qt.rgba(1, 1, 1, 0.14)
                    }
                    ToolbarButton {
                        objectName: "bringNoteFront"
                        visible: backend.notes.length > 1 && card.noteIndex < backend.notes.length - 1
                        iconName: "chevron-up"
                        tip: qsTr("Bring to front")
                        onClicked: win.bringNoteFront(card.noteIndex)
                    }
                }
            }

            NotePaper {
                id: paper
                visible: !card.isText
                anchors.fill: parent
                style: card.isText ? "lined" : card.note.style
                deco: card.isText ? "none" : card.note.deco
                imageSource: card.note.image ? backend.dataUrl + card.note.image : ""
            }

            TextEdit {
                id: editor
                objectName: "noteEditor"
                x: card.isText ? 8 : paper.writeLeft
                // The first line's baseline sits on the first ruled line.
                y: card.isText ? 6
                   : paper.style === "picture" ? paper.writeTop
                   : paper.firstRule - handMetrics.baseline * font.pixelSize
                width: card.isText ? card.width - 16 : card.width - paper.writeLeft - paper.writeRight
                height: card.isText ? Math.max(28, card.height - 12) : card.height - y - paper.writeBottom
                clip: !card.isText
                text: card.note.text
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: card.isText ? win.textColor : "#2f2a23"
                selectionColor: Qt.alpha(theme.accent, 0.35)
                selectedTextColor: card.isText ? win.textColor : "#2f2a23"
                font.family: card.isText ? win.textFont : "Caveat"
                // Text boxes scale their font proportionally when resized from any
                // corner; note cards size Caveat to land on the ruled lines.
                font.pixelSize: card.isText
                    ? Math.max(10, Math.min(72, Math.round(card.width * 0.095)))
                    : paper.lineGap / handMetrics.ratio
                enabled: !win.drawMode && !win.placeTextMode
                activeFocusOnPress: false
                Keys.onEscapePressed: focus = false
                onTextChanged: {
                    if (activeFocus)
                        backend.setNoteText(card.noteIndex, text)
                }

                Text {
                    visible: editor.text === "" && !editor.activeFocus
                    text: card.isText ? qsTr("Write here")
                        : card.selected ? qsTr("Click to write") : ""
                    color: card.isText ? win.inkSoft : Qt.rgba(0.18, 0.16, 0.14, 0.4)
                    font: editor.font
                }
            }

            // While writing, the top edge still moves the card or text box.
            MouseArea {
                enabled: card.editing
                visible: enabled
                y: card.isText ? -10 : -card.width * 0.06
                width: card.width
                height: card.isText ? 16 : card.width * 0.06 + paper.lineGap * 0.8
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

    // While placing a freeform text box, clicking anywhere drops it there.
    MouseArea {
        anchors.fill: parent
        z: 35
        enabled: win.placeTextMode
        visible: enabled
        cursorShape: Qt.IBeamCursor
        hoverEnabled: true
        onClicked: function(mouse) {
            const x = mouse.x / width
            const y = mouse.y / height
            noteLayer.pendingFocusIndex = backend.notes.length
            if (backend.addTextBox(x, y)) {
                win.placeTextMode = false
                win.selectObject("note", backend.notes.length - 1)
            } else {
                noteLayer.pendingFocusIndex = -1
            }
        }
        Rectangle {
            visible: parent.containsMouse
            x: parent.mouseX - 14
            y: parent.mouseY - 14
            width: 28
            height: 28
            radius: 6
            color: Qt.alpha(theme.accent, 0.22)
            border.color: theme.accent
            Text {
                anchors.centerIn: parent
                text: "T"
                color: win.ink
                font.pixelSize: 15
                font.bold: true
            }
        }
    }
}
