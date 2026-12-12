import QtQuick

Canvas {
    id: canvas

    property bool drawMode: false
    property bool eraser: false
    property bool highlighter: false
    property bool shapeMode: false
    property string shapeKind: "triangle"
    property string penColor: "#8a6a4a"
    property int penWidth: 3
    property string highlighterColor: "#f7e052"
    property int highlighterWidth: 18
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

    function cubicPoint(t, p0, p1, p2, p3) {
        const u = 1 - t
        return u * u * u * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t * p3
    }

    // Returns an array of pixel polylines for eraser hit-testing of a shape.
    function shapeHitPolylines(stroke, w, h) {
        const pts = flatten(stroke.points)
        if (pts.length < 4)
            return []
        const x0 = pts[0] * w, y0 = pts[1] * h
        const x1 = pts[2] * w, y1 = pts[3] * h
        const left = Math.min(x0, x1), right = Math.max(x0, x1)
        const top = Math.min(y0, y1), bottom = Math.max(y0, y1)
        const bw = right - left, bh = bottom - top
        const cx = (left + right) / 2, cy = (top + bottom) / 2
        const kind = stroke.shape

        if (kind === "triangle")
            return [[cx, top, right, bottom, left, bottom, cx, top]]
        if (kind === "rect")
            return [[left, top, right, top, right, bottom, left, bottom, left, top]]
        if (kind === "circle") {
            const poly = []
            const rx = bw / 2, ry = bh / 2
            const steps = 48
            for (let i = 0; i <= steps; ++i) {
                const a = (i / steps) * 2 * Math.PI
                poly.push(cx + rx * Math.cos(a), cy + ry * Math.sin(a))
            }
            return [poly]
        }
        if (kind === "star") {
            const poly = []
            for (let i = 0; i <= 10; ++i) {
                const a = -Math.PI / 2 + i * Math.PI / 5
                const r = (i % 2 === 0) ? 1.0 : 0.40
                poly.push(cx + (bw / 2) * r * Math.cos(a), cy + (bh / 2) * r * Math.sin(a))
            }
            return [poly]
        }
        if (kind === "heart") {
            const curves = [
                [0.50, 0.28, 0.40, 0.02, 0.02, 0.04, 0.02, 0.36],
                [0.02, 0.36, 0.02, 0.64, 0.28, 0.80, 0.50, 0.96],
                [0.50, 0.96, 0.72, 0.80, 0.98, 0.64, 0.98, 0.36],
                [0.98, 0.36, 0.98, 0.04, 0.60, 0.02, 0.50, 0.28]
            ]
            const poly = []
            for (let c = 0; c < curves.length; ++c) {
                const q = curves[c]
                for (let s = 0; s <= 12; ++s) {
                    const t = s / 12
                    poly.push(left + bw * cubicPoint(t, q[0], q[2], q[4], q[6]),
                              top + bh * cubicPoint(t, q[1], q[3], q[5], q[7]))
                }
            }
            return [poly]
        }
        if (kind === "arrow") {
            const angle = Math.atan2(y1 - y0, x1 - x0)
            const len = Math.hypot(x1 - x0, y1 - y0)
            const head = Math.min(Math.max(12, stroke.width * 3.5), len * 0.45)
            const hx1 = x1 - head * Math.cos(angle - 0.52), hy1 = y1 - head * Math.sin(angle - 0.52)
            const hx2 = x1 - head * Math.cos(angle + 0.52), hy2 = y1 - head * Math.sin(angle + 0.52)
            return [[x0, y0, x1, y1], [hx1, hy1, x1, y1, hx2, hy2]]
        }
        return []
    }

    function paintShape(ctx, stroke, w, h) {
        const pts = flatten(stroke.points)
        if (pts.length < 4)
            return
        const x0 = pts[0] * w, y0 = pts[1] * h
        const x1 = pts[2] * w, y1 = pts[3] * h
        const left = Math.min(x0, x1), right = Math.max(x0, x1)
        const top = Math.min(y0, y1), bottom = Math.max(y0, y1)
        const bw = right - left, bh = bottom - top
        const cx = (left + right) / 2, cy = (top + bottom) / 2
        if (bw < 1 && bh < 1)
            return

        ctx.save()
        ctx.strokeStyle = stroke.color
        ctx.lineWidth = stroke.width
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.globalAlpha = 1.0
        ctx.beginPath()

        const kind = stroke.shape
        if (kind === "triangle") {
            ctx.moveTo(cx, top)
            ctx.lineTo(right, bottom)
            ctx.lineTo(left, bottom)
            ctx.closePath()
        } else if (kind === "rect") {
            ctx.rect(left, top, bw, bh)
        } else if (kind === "circle") {
            const rx = bw / 2, ry = bh / 2
            const steps = 64
            for (let i = 0; i <= steps; ++i) {
                const a = (i / steps) * 2 * Math.PI
                const px = cx + rx * Math.cos(a), py = cy + ry * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.closePath()
        } else if (kind === "heart") {
            ctx.moveTo(left + bw * 0.50, top + bh * 0.28)
            ctx.bezierCurveTo(left + bw * 0.40, top + bh * 0.02,
                              left + bw * 0.02, top + bh * 0.04,
                              left + bw * 0.02, top + bh * 0.36)
            ctx.bezierCurveTo(left + bw * 0.02, top + bh * 0.64,
                              left + bw * 0.28, top + bh * 0.80,
                              left + bw * 0.50, top + bh * 0.96)
            ctx.bezierCurveTo(left + bw * 0.72, top + bh * 0.80,
                              left + bw * 0.98, top + bh * 0.64,
                              left + bw * 0.98, top + bh * 0.36)
            ctx.bezierCurveTo(left + bw * 0.98, top + bh * 0.04,
                              left + bw * 0.60, top + bh * 0.02,
                              left + bw * 0.50, top + bh * 0.28)
            ctx.closePath()
        } else if (kind === "star") {
            for (let i = 0; i < 10; ++i) {
                const a = -Math.PI / 2 + i * Math.PI / 5
                const r = (i % 2 === 0) ? 1.0 : 0.40
                const px = cx + (bw / 2) * r * Math.cos(a)
                const py = cy + (bh / 2) * r * Math.sin(a)
                if (i === 0) ctx.moveTo(px, py)
                else ctx.lineTo(px, py)
            }
            ctx.closePath()
        } else if (kind === "arrow") {
            const angle = Math.atan2(y1 - y0, x1 - x0)
            const len = Math.hypot(x1 - x0, y1 - y0)
            const head = Math.min(Math.max(12, stroke.width * 3.5), len * 0.45)
            ctx.moveTo(x0, y0)
            ctx.lineTo(x1, y1)
            ctx.moveTo(x1 - head * Math.cos(angle - 0.52), y1 - head * Math.sin(angle - 0.52))
            ctx.lineTo(x1, y1)
            ctx.lineTo(x1 - head * Math.cos(angle + 0.52), y1 - head * Math.sin(angle + 0.52))
        }

        ctx.stroke()
        ctx.restore()
    }

    function paintStroke(ctx, stroke, w, h) {
        if (stroke.tool === "shape") {
            paintShape(ctx, stroke, w, h)
            return
        }
        const points = flatten(stroke.points)
        if (points.length < 4)
            return
        const isHighlighter = stroke.tool === "highlighter"
        ctx.save()
        ctx.strokeStyle = stroke.color
        ctx.lineWidth = stroke.width
        ctx.lineCap = isHighlighter ? "square" : "round"
        ctx.lineJoin = "round"
        ctx.globalAlpha = isHighlighter ? (win.darkPage ? 0.34 : 0.42) : 1.0
        ctx.beginPath()
        ctx.moveTo(points[0] * w, points[1] * h)
        for (let i = 2; i + 1 < points.length; i += 2)
            ctx.lineTo(points[i] * w, points[i + 1] * h)
        ctx.stroke()
        ctx.restore()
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
    // the line intact. Shapes are erased whole when their outline is touched.
    function eraseAt(px, py) {
        const radius = eraserWidth / 2
        const next = []
        let changed = false
        for (let s = 0; s < strokes.length; ++s) {
            const stroke = strokes[s]
            if (stroke.tool === "shape") {
                const polylines = shapeHitPolylines(stroke, width, height)
                const hitRadius = radius + stroke.width * 0.4
                let hit = false
                for (let p = 0; p < polylines.length && !hit; ++p) {
                    const poly = polylines[p]
                    for (let i = 0; i + 3 < poly.length; i += 2) {
                        if (segmentDistance(poly[i], poly[i + 1], poly[i + 2], poly[i + 3], px, py) <= hitRadius) {
                            hit = true
                            break
                        }
                    }
                }
                if (hit)
                    changed = true
                else
                    next.push(stroke)
                continue
            }

            const points = flatten(stroke.points)
            const hitRadius = radius + (stroke.tool === "highlighter" ? stroke.width * 0.4 : 0)
            const runs = []
            let run = []
            for (let i = 0; i + 3 < points.length; i += 2) {
                const ax = points[i] * width, ay = points[i + 1] * height
                const bx = points[i + 2] * width, by = points[i + 3] * height
                if (segmentDistance(ax, ay, bx, by, px, py) <= hitRadius) {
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
            for (let r = 0; r < runs.length; ++r) {
                const piece = {color: stroke.color, width: stroke.width, points: runs[r]}
                if (stroke.tool)
                    piece.tool = stroke.tool
                next.push(piece)
            }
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
        for (let i = 0; i < strokes.length; ++i)
            canvas.paintStroke(ctx, strokes[i], width, height)
        if (current.length > 1 && !eraser) {
            const active = shapeMode
                ? {color: penColor, width: penWidth, tool: "shape", shape: shapeKind, points: current}
                : highlighter
                ? {color: highlighterColor, width: highlighterWidth, tool: "highlighter", points: current}
                : {color: penColor, width: penWidth, points: current}
            canvas.paintStroke(ctx, active, width, height)
        }
        if (eraser && erasing && eraserAt) {
            ctx.save()
            ctx.strokeStyle = win.darkPage ? "#d8d2c6" : "#6a5b47"
            ctx.lineWidth = 1
            ctx.beginPath()
            ctx.arc(eraserAt[0], eraserAt[1], eraserWidth / 2, 0, 2 * Math.PI)
            ctx.stroke()
            ctx.restore()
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
    onHighlighterChanged: {
        current = []
        requestPaint()
    }
    onShapeModeChanged: {
        current = []
        requestPaint()
    }
    Connections {
        target: win
        function onDarkPageChanged() { canvas.requestPaint() }
    }

    MouseArea {
        anchors.fill: parent
        enabled: canvas.drawMode
        preventStealing: true
        acceptedButtons: Qt.LeftButton
        cursorShape: canvas.eraser || canvas.shapeMode ? Qt.CrossCursor : Qt.ArrowCursor

        onPressed: function(mouse) {
            if (canvas.eraser) {
                canvas.erasing = true
                canvas.eraserAt = [mouse.x, mouse.y]
                canvas.eraseAt(mouse.x, mouse.y)
                canvas.requestPaint()
                return
            }
            const nx = Math.max(0, Math.min(1, mouse.x / width))
            const ny = Math.max(0, Math.min(1, mouse.y / height))
            current = canvas.shapeMode ? [[nx, ny], [nx, ny]] : [[nx, ny]]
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
            const nx = Math.max(0, Math.min(1, mouse.x / width))
            const ny = Math.max(0, Math.min(1, mouse.y / height))
            if (canvas.shapeMode)
                current = [current[0], [nx, ny]]
            else
                current.push([nx, ny])
            canvas.requestPaint()
        }
        onReleased: function(mouse) {
            if (canvas.eraser) {
                canvas.erasing = false
                canvas.eraserAt = null
                canvas.requestPaint()
                return
            }
            if (canvas.shapeMode) {
                if (current.length === 2) {
                    const dx = (current[1][0] - current[0][0]) * width
                    const dy = (current[1][1] - current[0][1]) * height
                    if (Math.hypot(dx, dy) >= 4) {
                        undoStack.push(strokes.slice())
                        strokes.push({
                            color: penColor,
                            width: penWidth,
                            tool: "shape",
                            shape: shapeKind,
                            points: [current[0][0], current[0][1], current[1][0], current[1][1]]
                        })
                        redoStack = []
                        save()
                    }
                }
            } else if (current.length > 1) {
                const flat = []
                for (let i = 0; i < current.length; ++i)
                    flat.push(current[i][0], current[i][1])
                undoStack.push(strokes.slice())
                const mark = highlighter
                    ? {color: highlighterColor, width: highlighterWidth, tool: "highlighter", points: flat}
                    : {color: penColor, width: penWidth, points: flat}
                strokes.push(mark)
                redoStack = []
                save()
            }
            current = []
            canvas.requestPaint()
        }
    }
}
