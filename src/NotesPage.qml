import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Item {
    id: notePage
    objectName: "notePage"

    property alias editor: noteEdit
    property var photoObstacles: []

    function syncPhotoObstacles(list) {
        photoObstacles = list || []
        reflowTimer.restart()
    }

    function textBounds() {
        const hasText = noteEdit.length > 0
        return {
            top: hasText ? notePage.noteY : 0,
            bottom: hasText ? notePage.noteY + noteEdit.contentHeight : 0,
            width: notePage.width,
            height: notePage.height
        }
    }

    function applyPhotoReflow() {
        if (noteEdit.width < 80)
            return
        noteEdit.loading = true
        backend.reflowTextAroundRects(noteEdit.textDocument, notePage.photoObstacles,
                                      noteEdit.width, noteEdit.leftPadding,
                                      noteEdit.rightPadding, noteEdit.topPadding)
        noteEdit.loading = false
        paperLines.requestPaint()
    }

    Timer {
        id: reflowTimer
        interval: 16
        onTriggered: notePage.applyPhotoReflow()
    }

    // A fresh note starts where the user clicks. Once there is text the normal
    // TextArea click/selection behaviour takes over again.
    property real noteX: 24
    property real noteY: 24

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
        objectName: "noteEdit"
        anchors.fill: parent
        leftPadding: notePage.noteX
        rightPadding: 24
        topPadding: notePage.noteY
        bottomPadding: 24
        textFormat: TextEdit.RichText
        wrapMode: TextArea.Wrap
        selectByMouse: true
        persistentSelection: true
        color: win.textColor
        placeholderTextColor: win.inkSoft
        selectedTextColor: theme.accentForeground
        selectionColor: theme.accent
        font.family: win.textFont
        font.italic: win.textItalic
        font.pixelSize: win.textSize
        // Material floats a non-empty placeholder above the writing, which
        // overlapped the first lines. Drop the hint as soon as there is text.
        placeholderText: noteEdit.text.length === 0 ? qsTr("Write a note") : ""
        background: Rectangle { color: "transparent" }
        property bool loading: false
        function loadFromBackend() {
            loading = true
            win.clearNoteSelection()
            backend.applyPageText(noteEdit.textDocument)
            loading = false
            reflowTimer.restart()
        }
        function syncBulletState() {
            if (noteEdit.activeFocus)
                win.onBulletLine = backend.isBulletLine(noteEdit.textDocument, noteEdit.cursorPosition)
        }
        function handleBulletEnter(event) {
            const pos = backend.handleBulletReturn(noteEdit.textDocument, noteEdit.cursorPosition)
            if (pos >= 0) {
                event.accepted = true
                noteEdit.cursorPosition = pos
                backend.storePageText(noteEdit.textDocument)
                syncBulletState()
            }
        }
        Keys.onReturnPressed: function(event) { handleBulletEnter(event) }
        Keys.onEnterPressed: function(event) { handleBulletEnter(event) }
        Component.onCompleted: {
            loadFromBackend()
            syncBulletState()
        }
        onTextChanged: {
            if (!loading) {
                backend.storePageText(noteEdit.textDocument)
                if (notePage.photoObstacles.length > 0)
                    reflowTimer.restart()
            }
            syncBulletState()
        }
        onSelectedTextChanged: {
            if (selectedText.length > 0) {
                win.activeNoteEdit = noteEdit
                win.rememberNoteSelection(noteEdit, selectionStart, selectionEnd,
                                          selectedText)
            }
        }
        onCursorPositionChanged: {
            // Placing the caret somewhere with no selection drops the saved
            // range; the toolbar button never moves the cursor, so a real
            // selection survives opening the palette.
            if (selectedText.length === 0 && win.colorSelTarget === noteEdit)
                win.clearNoteSelection()
            syncBulletState()
        }
        onActiveFocusChanged: {
            if (activeFocus) {
                win.activeNoteEdit = noteEdit
                syncBulletState()
            }
        }
        onContentHeightChanged: paperLines.requestPaint()
        onLineCountChanged: paperLines.requestPaint()
        onTopPaddingChanged: { paperLines.requestPaint(); if (notePage.photoObstacles.length > 0) reflowTimer.restart() }
        onWidthChanged: if (notePage.photoObstacles.length > 0) reflowTimer.restart()
        onFontChanged: if (notePage.photoObstacles.length > 0) reflowTimer.restart()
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

    Connections {
        target: backend
        function onPageChanged() { noteEdit.loadFromBackend(); notePage.resetAnchor() }
        function onDateChanged() { noteEdit.loadFromBackend(); notePage.resetAnchor() }
        function onStyleChanged() { notePage.resetAnchor() }
    }
}
