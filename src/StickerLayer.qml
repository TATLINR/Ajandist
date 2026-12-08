import QtQuick

// Emoji stickers of the open day. Positions are fractions of the page, like
// the drawing, so they stay in place when the window is resized.
Item {
    id: stickerLayer

    Repeater {
        model: backend.stickers
        delegate: PageObject {
            id: sticker
            required property var modelData
            required property int index
            objectName: "sticker"
            kind: "sticker"
            objectIndex: index
            pageLayer: stickerLayer
            xFraction: modelData.x
            yFraction: modelData.y
            liveWidth: 46 * (modelData.s === undefined ? 1 : modelData.s)
            minimumWidth: 23
            maximumWidth: 184
            removeTip: qsTr("Remove sticker")
            onMoved: (x, y) => backend.moveSticker(index, x, y)
            onResized: width => backend.resizeSticker(index, width / 46)
            onRemoveRequested: backend.removeSticker(index)

            Text {
                anchors.centerIn: parent
                text: modelData.glyph
                font.family: ui.emoji
                font.pixelSize: sticker.width * 0.7
                rotation: ((index * 37) % 17) - 8
            }
        }
    }

    // While a sticker waits to be placed, the whole page takes one click.
    MouseArea {
        anchors.fill: parent
        z: 10
        enabled: win.stickerGlyph !== ""
        visible: enabled
        cursorShape: Qt.CrossCursor
        hoverEnabled: true
        onClicked: function(mouse) {
            backend.addSticker(win.stickerGlyph, mouse.x / width, mouse.y / height)
            win.stickerGlyph = ""
        }
        Text {
            visible: parent.containsMouse
            x: parent.mouseX - width / 2
            y: parent.mouseY - height / 2
            text: win.stickerGlyph
            font.family: ui.emoji
            font.pixelSize: 32
            opacity: 0.6
        }
    }
}
