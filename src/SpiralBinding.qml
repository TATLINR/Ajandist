import QtQuick

// Metal coil rings. `twoPages` joins two facing pages through the centre gap;
// otherwise the rings wrap round the bound left edge of a single sheet.
Canvas {
    id: coil

    property bool twoPages: true
    readonly property real step: 26

    onPaint: {
        const ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)
        const count = Math.floor(height / step)
        const top = (height - (count - 1) * step) / 2
        const holeShade = win.darkPage ? "rgba(0,0,0,0.85)" : "rgba(60,45,30,0.55)"
        const left = twoPages ? 9 : width - 10
        const right = width - 9
        for (let i = 0; i < count; ++i) {
            const y = top + i * step
            // Punched holes in the paper.
            ctx.fillStyle = holeShade
            ctx.beginPath()
            ctx.arc(right, y, 3.6, 0, 2 * Math.PI)
            ctx.fill()
            if (twoPages) {
                ctx.beginPath()
                ctx.arc(left, y, 3.6, 0, 2 * Math.PI)
                ctx.fill()
            }
            // Ring: dark edge, metal body, thin highlight.
            const startX = twoPages ? left : 2
            const lift = twoPages ? 11 : 8
            const passes = [
                { w: 4.6, c: win.darkPage ? "#0a0a0b" : "rgba(40,34,28,0.55)" },
                { w: 3.0, c: win.darkPage ? "#6f6e76" : "#9d9aa3" },
                { w: 1.1, c: win.darkPage ? "#b9b8c0" : "#e9e7ee" }
            ]
            for (let p = 0; p < passes.length; ++p) {
                ctx.strokeStyle = passes[p].c
                ctx.lineWidth = passes[p].w
                ctx.lineCap = "round"
                ctx.beginPath()
                ctx.moveTo(startX, y - (p === 2 ? 0.6 : 0))
                ctx.bezierCurveTo(startX + 2, y - lift, right - 2, y - lift, right, y - (p === 2 ? 0.6 : 0))
                ctx.stroke()
            }
        }
    }

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onTwoPagesChanged: requestPaint()
    Connections { target: win; function onDarkPageChanged() { coil.requestPaint() } }
    Component.onCompleted: requestPaint()
}
