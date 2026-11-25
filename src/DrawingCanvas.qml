import QtQuick

Canvas {
    id: canvas

    property bool drawMode: false
    property string penColor: "#FFD60A"
    property int penWidth: 3
    property var strokes: []
    property var redoStack: []
    property var current: []

    function load() {
        strokes = backend.strokes
        redoStack = []
        current = []
        requestPaint()
    }

    function undo() {
        if (!strokes.length)
            return
        redoStack.push(strokes.pop())
        backend.saveStrokes(strokes)
        requestPaint()
    }

    function redo() {
        if (!redoStack.length)
            return
        strokes.push(redoStack.pop())
        backend.saveStrokes(strokes)
        requestPaint()
    }

    function clear() {
        if (!strokes.length)
            return
        redoStack = strokes
        strokes = []
        backend.saveStrokes(strokes)
        requestPaint()
    }

    function paintStroke(ctx, stroke, w, h) {
        let points = stroke.points
        if (!points || points.length < 4)
            return
        // A live stroke is built from pairs; saved strokes are flat numbers.
        if (Array.isArray(points[0])) {
            const flat = []
            for (let i = 0; i < points.length; ++i)
                flat.push(points[i][0], points[i][1])
            points = flat
        }
        ctx.strokeStyle = stroke.color
        ctx.lineWidth = stroke.width
        ctx.beginPath()
        ctx.moveTo(points[0] * w, points[1] * h)
        for (let i = 2; i + 1 < points.length; i += 2)
            ctx.lineTo(points[i] * w, points[i + 1] * h)
        ctx.stroke()
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        for (let i = 0; i < strokes.length; ++i)
            canvas.paintStroke(ctx, strokes[i], width, height)
        if (current.length > 1)
            canvas.paintStroke(ctx, {color: penColor, width: penWidth, points: current}, width, height)
    }

    Component.onCompleted: load()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    MouseArea {
        anchors.fill: parent
        enabled: canvas.drawMode
        preventStealing: true
        acceptedButtons: Qt.LeftButton

        onPressed: function(mouse) {
            current = [[mouse.x / width, mouse.y / height]]
            canvas.requestPaint()
        }
        onPositionChanged: function(mouse) {
            if (!pressed)
                return
            current.push([mouse.x / width, mouse.y / height])
            canvas.requestPaint()
        }
        onReleased: function(mouse) {
            if (current.length > 1) {
                const flat = []
                for (let i = 0; i < current.length; ++i)
                    flat.push(current[i][0], current[i][1])
                strokes.push({color: penColor, width: penWidth, points: flat})
                redoStack = []
                backend.saveStrokes(strokes)
            }
            current = []
            canvas.requestPaint()
        }
    }
}
