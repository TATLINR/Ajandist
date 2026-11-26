import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Item {
    id: notePage
    objectName: "notePage"

    // A fresh note starts where the user clicks. Once there is text the normal
    // TextArea click/selection behaviour takes over again.
    property real noteX: 24
    property real noteY: 24

    // The page type decides what the ruled background looks like; the text
    // itself is one field so the chosen writing style applies to all of it.
    Canvas {
        id: paperLines
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = win.rule
            ctx.fillStyle = win.rule
            ctx.lineWidth = 1
            if (backend.pageType === "lines") {
                for (let y = 48; y < height; y += 40) {
                    ctx.beginPath()
                    ctx.moveTo(24, y)
                    ctx.lineTo(width - 24, y)
                    ctx.stroke()
                }
            } else if (backend.pageType === "dots") {
                for (let y = 40; y < height; y += 32)
                    for (let x = 32; x < width; x += 32) {
                        ctx.beginPath()
                        ctx.arc(x, y, 1.2, 0, 2 * Math.PI)
                        ctx.fill()
                    }
            }
        }
        Component.onCompleted: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections { target: backend; function onPageChanged() { paperLines.requestPaint() } }
    }

    TextArea {
        id: noteEdit
        anchors.fill: parent
        leftPadding: notePage.noteX
        rightPadding: 24
        topPadding: notePage.noteY
        bottomPadding: 24
        text: backend.pageText
        wrapMode: TextArea.Wrap
        color: win.textColor
        placeholderTextColor: win.inkSoft
        font.family: win.textFont
        font.italic: win.textItalic
        font.pixelSize: win.textSize
        placeholderText: qsTr("Your note...")
        background: Rectangle { color: "transparent" }
        onTextChanged: {
            if (text !== backend.pageText)
                backend.setPageText(text)
        }
    }

    MouseArea {
        id: noteStartArea
        objectName: "noteStartArea"
        anchors.fill: parent
        z: 2
        enabled: noteEdit.text.trim() === ""
        onClicked: function(mouse) {
            notePage.noteX = Math.max(12, Math.min(mouse.x, width - 80))
            notePage.noteY = Math.max(12, Math.min(mouse.y, height - 40))
            noteEdit.forceActiveFocus()
        }
    }

    Connections {
        target: backend
        function onPageChanged() {
            notePage.noteX = 24
            notePage.noteY = 24
        }
        function onDateChanged() {
            notePage.noteX = 24
            notePage.noteY = 24
        }
    }
}
