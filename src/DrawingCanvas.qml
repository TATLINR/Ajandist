import QtQuick

Canvas {
    id: canvas

    property bool drawMode: false
    property bool eraser: false
    property string penColor: "#8a6a4a"
    property int penWidth: 3
    property int eraserWidth: 16
    property var strokes: []
    property var redoStack: []
    property var undoStack: []
    property var current: []
    property var eraserAt: null
    property bool erasing: false

    function load() {
        strokes = backend.strokes
        redoStack = []
        undoStack = []
        current = []
        eraserAt = null
        erasing = false
        requestPaint()
    }

    function save() {
        backend.saveStrokes(strokes)
        requestPaint()
    }

    function undo() {
        if (undoStack.length) {
            redoStack.push({snapshot: strokes})
            strokes = undoStack.pop()
            save()
            return
        }
        if (!strokes.length)
            return
        redoStack.push(strokes.pop())
        save()
    }

    function redo() {
        if (!redoStack.length)
            return
        const last = redoStack[redoStack.length - 1]
        if (last && last.snapshot) {
            undoStack.push(strokes)
            strokes = redoStack.pop().snapshot
        } else {
            strokes.push(redoStack.pop())
        }
        save()
    }

    function clear() {
        if (!strokes.length)
            return
        undoStack.push(strokes)
        strokes = []
        redoStack = []
        save()
    }

    function flatten(points) {
        if (!points || !points.length)
            return []
        if (!Array.isArray(points[0]))
            return points
        const flat = []
        for (let i = 0; i < points.length; ++i)
            flat.push(points[i][0], points[i][1])
        return flat
    }

    function paintStroke(ctx, stroke, w, h) {
        const points = flatten(stroke.points)
        if (points.length < 4)
            return
        ctx.strokeStyle = stroke.color
        ctx.lineWidth = stroke.width
        ctx.beginPath()
        ctx.moveTo(points[0] * w, points[1] * h)
        for (let i = 2; i + 1 < points.length; i += 2)
            ctx.lineTo(points[i] * w, points[i + 1] * h)
        ctx.stroke()
    }

    // Shortest distance from the eraser point to one line segment.
    function segmentDistance(ax, ay, bx, by, px, py) {
        const dx = bx - ax, dy = by - ay
        const length = dx * dx + dy * dy
        let t = length > 0 ? ((px - ax) * dx + (py - ay) * dy) / length : 0
        t = Math.max(0, Math.min(1, t))
        const qx = ax + t * dx, qy = ay + t * dy
        return Math.sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy))
    }

    // Erase only the part of a stroke under the rubber, keeping the rest of
    // the line intact. A full snapshot is kept so undo restores exactly what
    // was there before the eraser touched the page.
    function eraseAt(px, py) {
        const radius = eraserWidth / 2
        const next = []
        let changed = false
        for (let s = 0; s < strokes.length; ++s) {
            const stroke = strokes[s]
            const points = flatten(stroke.points)
            const runs = []
            let run = []
            for (let i = 0; i + 3 < points.length; i += 2) {
                const ax = points[i] * width, ay = points[i + 1] * height
                const bx = points[i + 2] * width, by = points[i + 3] * height
                if (segmentDistance(ax, ay, bx, by, px, py) <= radius) {
                    if (run.length) {
                        runs.push(run)
                        run = []
                    }
                } else {
                    if (!run.length)
                        run.push(points[i], points[i + 1])
                    run.push(points[i + 2], points[i + 3])
                }
            }
            if (run.length)
                runs.push(run)
            if (runs.length !== 1 || (runs.length && runs[0].length !== points.length))
                changed = true
            for (let r = 0; r < runs.length; ++r)
                next.push({color: stroke.color, width: stroke.width, points: runs[r]})
        }
        if (changed) {
            undoStack.push(strokes)
            strokes = next
            redoStack = []
            save()
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        for (let i = 0; i < strokes.length; ++i)
            canvas.paintStroke(ctx, strokes[i], width, height)
        if (current.length > 1 && !eraser)
            canvas.paintStroke(ctx, {color: penColor, width: penWidth, points: current}, width, height)
        if (eraser && erasing && eraserAt) {
            ctx.strokeStyle = win.darkPage ? "#d8d2c6" : "#6a5b47"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.arc(eraserAt[0], eraserAt[1], eraserWidth / 2, 0, 2 * Math.PI)
            ctx.stroke()
        }
    }

    Component.onCompleted: load()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onEraserChanged: {
        current = []
        erasing = false
        eraserAt = null
        requestPaint()
    }

    MouseArea {
        anchors.fill: parent
        enabled: canvas.drawMode
        preventStealing: true
        acceptedButtons: Qt.LeftButton
        cursorShape: canvas.eraser ? Qt.CrossCursor : Qt.ArrowCursor

        onPressed: function(mouse) {
            if (canvas.eraser) {
                canvas.erasing = true
                canvas.eraserAt = [mouse.x, mouse.y]
                canvas.eraseAt(mouse.x, mouse.y)
                canvas.requestPaint()
                return
            }
            current = [[mouse.x / width, mouse.y / height]]
            canvas.requestPaint()
        }
        onPositionChanged: function(mouse) {
            if (!pressed)
                return
            if (canvas.eraser) {
                canvas.eraserAt = [mouse.x, mouse.y]
                canvas.eraseAt(mouse.x, mouse.y)
                canvas.requestPaint()
                return
            }
            current.push([mouse.x / width, mouse.y / height])
            canvas.requestPaint()
        }
        onReleased: function(mouse) {
            if (canvas.eraser) {
                canvas.erasing = false
                canvas.eraserAt = null
                canvas.requestPaint()
                return
            }
            if (current.length > 1) {
                const flat = []
                for (let i = 0; i < current.length; ++i)
                    flat.push(current[i][0], current[i][1])
                undoStack.push(strokes)
                strokes.push({color: penColor, width: penWidth, points: flat})
                redoStack = []
                save()
            }
            current = []
            canvas.requestPaint()
        }
    }
}
