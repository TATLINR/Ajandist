import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// One physical sheet of the book. In a wide window two of these sit side by
// side; otherwise a single sheet fills the page area.
Item {
    id: sheet

    property string side: "single" // "single", "left" or "right"
    property string pageSource: "qrc:/NotesPage.qml"
    property bool drawHere: false
    property alias canvas: drawingCanvas

    signal turn(int delta)

    Rectangle {
        anchors.fill: paper
        anchors.topMargin: 8
        anchors.leftMargin: 8
        z: 0
        radius: Math.min(6, theme.radius)
        color: "#000000"
        opacity: 0.3
    }

    Rectangle {
        id: paper
        anchors.fill: parent
        anchors.margins: win.compact ? 6 : 12
        z: 1
        radius: Math.min(3, theme.radius)
        border.color: win.pageBorder
        border.width: 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: win.pageTop }
            GradientStop { position: 0.55; color: win.pageMid }
            GradientStop { position: 1.0; color: win.pageBottom }
        }

        // Faint paper grain, fixed in place so it never shimmers.
        Canvas {
            id: grain
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.fillStyle = win.grainColor
                let seed = 7
                for (let i = 0; i < 900; ++i) {
                    seed = (seed * 1103515245 + 12345) & 0x7fffffff
                    const x = (seed % 1000) / 1000 * width
                    seed = (seed * 1103515245 + 12345) & 0x7fffffff
                    const y = (seed % 1000) / 1000 * height
                    ctx.fillRect(x, y, 1.2, 1.2)
                }
            }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections { target: win; function onDarkPageChanged() { grain.requestPaint() } }
        }

        // The bound edge: outer left on a single/left sheet, gutter on the
        // right of the left sheet when the book is open.
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 18
            visible: sheet.side !== "left"
            gradient: Gradient {
                GradientStop { position: 0.0; color: win.spineTop }
                GradientStop { position: 0.5; color: win.spineMid }
                GradientStop { position: 1.0; color: win.spineBottom }
            }
        }
        Rectangle {
            x: 18
            width: 1
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: win.spineLine
            visible: sheet.side !== "left"
        }
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 18
            visible: sheet.side === "left"
            gradient: Gradient {
                GradientStop { position: 0.0; color: win.spineBottom }
                GradientStop { position: 0.5; color: win.spineMid }
                GradientStop { position: 1.0; color: win.spineTop }
            }
        }
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 18
            width: 1
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: win.spineLine
            visible: sheet.side === "left"
        }

        Item {
            id: pageSurface
            anchors.fill: parent
            anchors.leftMargin: win.compact ? (sheet.side === "left" ? 10 : 22)
                                            : (sheet.side === "left" ? 16 : 30)
            anchors.rightMargin: win.compact ? (sheet.side === "left" ? 22 : 10)
                                             : (sheet.side === "left" ? 30 : 16)
            anchors.topMargin: win.compact ? 8 : 14
            anchors.bottomMargin: win.compact ? 8 : 16
            transform: Translate { id: flipShift; x: 0 }

            Loader {
                anchors.fill: parent
                source: sheet.pageSource
            }

            // Drawings live on the page they were made on and reload with it.
            DrawingCanvas {
                id: drawingCanvas
                objectName: sheet.drawHere ? "drawingCanvas" : ""
                anchors.fill: parent
                z: 5
                visible: sheet.drawHere
                enabled: sheet.drawHere
                drawMode: win.drawMode
                eraser: win.eraserMode
                penColor: win.penColor
                penWidth: win.penWidth
                eraserWidth: win.eraserWidth
            }
        }

        // Only the outer edge of a sheet turns the page; the gutter is quiet.
        MouseArea {
            anchors.left: parent.left
            anchors.leftMargin: 2
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 28
            z: 7
            visible: sheet.side !== "right"
            enabled: !win.drawMode && sheet.side !== "right"
            hoverEnabled: true
            onClicked: sheet.turn(-1)
            Rectangle {
                anchors.fill: parent
                radius: 4
                color: win.darkPage ? "#f2eadb" : "#8a6a4a"
                opacity: parent.containsMouse ? 0.12 : 0
            }
            Label {
                anchors.centerIn: parent
                text: "‹"
                color: win.inkSoft
                font.pixelSize: 26
                opacity: parent.containsMouse ? 1 : 0.25
            }
        }
        MouseArea {
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 28
            z: 7
            visible: sheet.side !== "left"
            enabled: !win.drawMode && sheet.side !== "left"
            hoverEnabled: true
            onClicked: sheet.turn(1)
            Rectangle {
                anchors.fill: parent
                radius: 4
                color: win.darkPage ? "#f2eadb" : "#8a6a4a"
                opacity: parent.containsMouse ? 0.12 : 0
            }
            Label {
                anchors.centerIn: parent
                text: "›"
                color: win.inkSoft
                font.pixelSize: 26
                opacity: parent.containsMouse ? 1 : 0.25
            }
        }

        ParallelAnimation {
            id: flip
            NumberAnimation {
                target: pageSurface
                property: "opacity"
                from: 0.45
                to: 1
                duration: 240
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                target: flipShift
                property: "x"
                from: 14
                to: 0
                duration: 240
                easing.type: Easing.OutQuad
            }
        }

        Connections {
            target: backend
            function onPageChanged() { drawingCanvas.load() }
            function onDateChanged() { flip.start() }
        }
    }
}
