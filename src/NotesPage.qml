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
        noteFlick.contentY = 0
    }

    // The page type decides what the ruled background looks like; lines scroll
    // smoothly with the note area as the page grows downward.
    Canvas {
        id: paperLines
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = win.rule
            ctx.fillStyle = win.rule
            ctx.lineWidth = 1
            const scrollY = noteFlick.contentY
            if (backend.pageType === "lines") {
                const step = notePage.lineStep
                let y = notePage.firstBaseline - (scrollY % step)
                while (y - step >= 24)
                    y -= step
                for (; y < height; y += step) {
                    ctx.beginPath()
                    ctx.moveTo(24, y)
                    ctx.lineTo(width - 24, y)
                    ctx.stroke()
                }
            } else if (backend.pageType === "dots") {
                const off = scrollY % 32
                for (let y = 40 - off; y < height; y += 32) {
                    if (y < 12) continue
                    for (let x = 32; x < width; x += 32) {
                        ctx.beginPath()
                        ctx.arc(x, y, 1.2, 0, 2 * Math.PI)
                        ctx.fill()
                    }
                }
            } else if (backend.pageType === "grid") {
                const step = 32
                const off = scrollY % step
                ctx.globalAlpha = 0.65
                for (let x = 24; x < width - 20; x += step) {
                    ctx.beginPath()
                    ctx.moveTo(x, 24)
                    ctx.lineTo(x, height - 24)
                    ctx.stroke()
                }
                for (let y = 24 - off; y < height - 24; y += step) {
                    if (y < 24) continue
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

    Flickable {
        id: noteFlick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, noteEdit.contentHeight + noteEdit.topPadding + noteEdit.bottomPadding + 36)
        boundsBehavior: Flickable.StopAtBounds
        onContentYChanged: paperLines.requestPaint()

        function ensureVisible(r) {
            if (contentY >= r.y - 16)
                contentY = Math.max(0, r.y - 16)
            else if (contentY + height <= r.y + r.height + 24)
                contentY = Math.min(Math.max(0, contentHeight - height), r.y + r.height + 24 - height)
        }

        TextArea {
            id: noteEdit
            objectName: "noteEdit"
            x: 0
            y: 0
            width: noteFlick.width
            height: Math.max(noteFlick.height, contentHeight + topPadding + bottomPadding + 36)
            leftPadding: notePage.noteX
            rightPadding: 24
            topPadding: notePage.noteY
            bottomPadding: 36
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
            placeholderText: noteEdit.length === 0 ? qsTr("Write a note") : ""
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
                    noteFlick.ensureVisible(noteEdit.cursorRectangle)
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
            onCursorRectangleChanged: if (activeFocus) noteFlick.ensureVisible(cursorRectangle)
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

        ScrollBar.vertical: ScrollBar {
            policy: noteFlick.contentHeight > noteFlick.height + 8 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        }
    }

    MouseArea {
        id: noteStartArea
        objectName: "noteStartArea"
        anchors.fill: parent
        z: 2
        enabled: noteEdit.length === 0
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
