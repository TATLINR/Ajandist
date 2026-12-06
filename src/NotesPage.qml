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

    // Patterns offered by the notes page itself in the open-book view, where
    // the toolbar hides the page selector. "agenda" shows a plain sheet.
    readonly property var patternIds: ["lines", "grid", "dots", "blank"]
    readonly property var patternNames: [qsTr("Lines"), qsTr("Grid"),
                                         qsTr("Dots"), qsTr("Blank")]
    readonly property int patternIndex: {
        const i = patternIds.indexOf(backend.pageType)
        return i >= 0 ? i : patternIds.indexOf("blank")
    }

    // The ruling follows the real text line height, so every written line sits
    // on a line instead of floating above the first one at the top of the page.
    readonly property bool ruled: backend.pageType === "lines"
    readonly property real lineStep: {
        if (noteEdit.lineCount > 0 && noteEdit.contentHeight > 0)
            return noteEdit.contentHeight / noteEdit.lineCount
        return Math.max(16, Math.ceil(inkMetrics.height))
    }
    readonly property real firstBaseline: noteEdit.topPadding + inkMetrics.ascent

    FontMetrics {
        id: inkMetrics
        font: noteEdit.font
        onFontChanged: paperLines.requestPaint()
    }

    function alignedTop(y) {
        return Math.max(12, Math.min(y, height - 40))
    }

    function resetAnchor() {
        noteX = 24
        noteY = 24
    }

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
                const step = notePage.lineStep
                let y = notePage.firstBaseline
                while (y - step >= 24)
                    y -= step
                for (; y < height; y += step) {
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
            } else if (backend.pageType === "grid") {
                // Squared paper: even 32 px cells that start where the writing
                // margins do, so the first line sits inside the grid.
                const step = 32
                ctx.globalAlpha = 0.65
                for (let x = 24; x < width - 20; x += step) {
                    ctx.beginPath()
                    ctx.moveTo(x, 24)
                    ctx.lineTo(x, height - 24)
                    ctx.stroke()
                }
                for (let y = 24; y < height - 24; y += step) {
                    ctx.beginPath()
                    ctx.moveTo(24, y)
                    ctx.lineTo(width - 24, y)
                    ctx.stroke()
                }
                ctx.globalAlpha = 1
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
        // Material floats a non-empty placeholder above the writing, which
        // overlapped the first lines. Drop the hint as soon as there is text.
        placeholderText: noteEdit.text.length === 0 ? qsTr("Your note...") : ""
        background: Rectangle { color: "transparent" }
        onTextChanged: {
            if (text !== backend.pageText)
                backend.setPageText(text)
        }
        onContentHeightChanged: paperLines.requestPaint()
        onLineCountChanged: paperLines.requestPaint()
        onTopPaddingChanged: paperLines.requestPaint()
    }

    MouseArea {
        id: noteStartArea
        objectName: "noteStartArea"
        anchors.fill: parent
        z: 2
        enabled: noteEdit.text.trim() === ""
        onClicked: function(mouse) {
            notePage.noteX = Math.max(12, Math.min(mouse.x, width - 80))
            notePage.noteY = notePage.alignedTop(mouse.y)
            noteEdit.forceActiveFocus()
        }
    }

    // In the open book the toolbar has no page selector, so the notes page
    // carries its own shape picker: lined, squared, dotted or plain.
    SmallComboBox {
        id: patternBox
        objectName: "notePatternBox"
        visible: win.spread
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 10
        anchors.rightMargin: 10
        width: 104
        z: 4
        model: notePage.patternNames
        currentIndex: 0
        Material.foreground: win.ink
        ToolTip.visible: hovered
        ToolTip.text: qsTr("Page shape")
        background: Rectangle {
            color: win.darkPage ? "#1f1f1f" : "#e9dfcc"
            border.color: win.rule
            border.width: 1
            radius: 3
        }
        // Keep the label in step with the saved page even after the user picks
        // a value, which would otherwise break a plain currentIndex binding.
        Binding {
            target: patternBox
            property: "currentIndex"
            value: notePage.patternIndex
            restoreMode: Binding.RestoreNone
        }
        onActivated: function(index) { backend.setPageType(notePage.patternIds[index]) }
    }

    Connections {
        target: backend
        function onPageChanged() { notePage.resetAnchor() }
        function onDateChanged() { notePage.resetAnchor() }
        function onStyleChanged() { notePage.resetAnchor() }
    }
}
