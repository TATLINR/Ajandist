import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One physical sheet of the book. In a wide window two of these sit side by
// side; otherwise a single sheet fills the page area.
Item {
    id: sheet

    property string side: "single" // "single", "left" or "right"
    property string pageSource: "qrc:/NotesPage.qml"
    property bool drawHere: false
    property bool dayHeader: true
    property int pageSlot: 0
    property alias canvas: drawingCanvas
    property alias pageItem: pageLoader.item
    property alias imagesLayer: imageLayer

    function syncPhotoObstacles() {
        if (pageLoader.item && pageLoader.item.syncPhotoObstacles)
            pageLoader.item.syncPhotoObstacles(sheet.drawHere ? imageLayer.photoObstacles() : [])
    }

    // The bound edge needs room for the spiral holes.
    readonly property int bindMargin: win.phone ? 10 : 22

    signal turn(int delta)

    // Layered soft shadow; plain rectangles work on every renderer.
    Repeater {
        model: 4
        delegate: Rectangle {
            anchors.fill: paper
            anchors.margins: -index * 2
            anchors.topMargin: -index * 2 + 3 + index * 2
            anchors.bottomMargin: -index * 2 - 4 - index * 2
            radius: paper.radius + index * 2
            color: "#000000"
            opacity: (win.darkPage ? 0.22 : 0.13) / (index + 1)
        }
    }

    Rectangle {
        id: paper
        anchors.fill: parent
        radius: 14
        border.color: win.pageBorder
        border.width: 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: win.pageTop }
            GradientStop { position: 1.0; color: win.pageBottom }
        }

    }

    // A soft fold shadow on the bound edge.
    Rectangle {
        visible: sheet.side === "left" || sheet.side === "right" || sheet.side === "single"
        anchors.top: paper.top
        anchors.bottom: paper.bottom
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        x: sheet.side === "left" ? paper.width - width - 1 : 1
        width: 34
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: sheet.side === "left" ? "transparent" : Qt.rgba(0, 0, 0, win.darkPage ? 0.35 : 0.07) }
            GradientStop { position: 1.0; color: sheet.side === "left" ? Qt.rgba(0, 0, 0, win.darkPage ? 0.35 : 0.07) : "transparent" }
        }
    }

    ColumnLayout {
        anchors.fill: paper
        anchors.leftMargin: (sheet.dayHeader ? (win.phone ? 10 : win.compact ? 14 : 26) : 6) + (sheet.side === "left" ? 0 : sheet.bindMargin)
        anchors.rightMargin: (sheet.dayHeader ? (win.phone ? 10 : win.compact ? 14 : 26) : 6) + (sheet.side === "left" ? sheet.bindMargin : 0)
        anchors.topMargin: sheet.dayHeader ? (win.phone ? 10 : win.compact ? 12 : 20) : 6
        anchors.bottomMargin: sheet.dayHeader ? (win.phone ? 8 : win.compact ? 10 : 18) : 6
        spacing: sheet.dayHeader ? (win.phone ? 6 : win.compact ? 8 : 12) : 0

        // Day heading: large date on the planning page, a quiet title on
        // the notes page so both halves of the book line up.
        RowLayout {
            id: header
            Layout.fillWidth: true
            Layout.preferredHeight: win.compact ? 44 : 56
            visible: sheet.dayHeader
            spacing: 14

            readonly property var parts: backend.date.split("-")
            readonly property var day: new Date(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2]))

            Text {
                visible: sheet.side !== "right"
                text: header.parts[2]
                color: win.ink
                font.family: ui.serif
                font.pixelSize: win.compact ? 36 : 46
                font.weight: Font.Bold
                Layout.alignment: Qt.AlignVCenter
            }
            ColumnLayout {
                spacing: 0
                Layout.alignment: Qt.AlignVCenter
                Text {
                    text: sheet.side === "right" ? qsTr("Notes")
                                                 : Qt.locale().dayName(header.day.getDay(), Locale.LongFormat)
                    color: win.ink
                    font.pixelSize: win.compact ? 14 : 16
                    font.weight: Font.DemiBold
                }
                Text {
                    text: sheet.side === "right"
                          ? win.pageTypeNames[Math.max(0, win.pageTypes.indexOf(
                                backend.pageType === "agenda" ? "blank" : backend.pageType))]
                          : Qt.locale().monthName(header.day.getMonth(), Locale.LongFormat) + " " + header.parts[0]
                    color: win.inkSoft
                    font.pixelSize: 12
                }
            }
            Item { Layout.fillWidth: true; Layout.minimumWidth: 0 }

            // Labels of the day as soft chips; the notes page shows the
            // sticker hint instead.
            Row {
                visible: sheet.side !== "right"
                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                spacing: 6
                Repeater {
                    model: backend.labels
                    delegate: Rectangle {
                        height: 24
                        width: chipText.implicitWidth + 24
                        radius: 12
                        color: Qt.alpha(win.labelColor(modelData), win.darkPage ? 0.25 : 0.16)
                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 6
                                radius: 3
                                color: win.labelColor(modelData)
                            }
                            Text {
                                id: chipText
                                text: win.labelName(modelData)
                                color: win.ink
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: sheet.dayHeader
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: win.rule
        }

        Item {
            id: pageSurface
            Layout.fillWidth: true
            Layout.fillHeight: true
            transform: Translate { id: flipShift; x: 0 }

            Loader {
                id: pageLoader
                anchors.fill: parent
                source: sheet.pageSource
                onLoaded: sheet.syncPhotoObstacles()
            }

            Binding {
                target: pageLoader.item
                property: "pageSlot"
                value: sheet.pageSlot
                when: pageLoader.item !== null && pageLoader.item.hasOwnProperty("pageSlot")
            }

            // A click on empty paper behind page objects clears the selection
            // and passes straight through to the text editor underneath.
            MouseArea {
                anchors.fill: parent
                z: 2
                enabled: sheet.visible && sheet.drawHere && win.selectedKind !== ""
                         && !win.drawMode && win.stickerGlyph === "" && !win.placeTextMode
                propagateComposedEvents: true
                onPressed: function(mouse) {
                    win.clearSelection()
                    mouse.accepted = false
                }
            }

            NoteLayer {
                anchors.fill: parent
                z: 2.5
                visible: sheet.visible && sheet.drawHere
                enabled: sheet.visible && sheet.drawHere
            }

            ImageLayer {
                id: imageLayer
                anchors.fill: parent
                z: 3
                visible: sheet.visible && sheet.drawHere
                enabled: sheet.visible && sheet.drawHere
                onLayoutChanged: sheet.syncPhotoObstacles()
            }

            StickerLayer {
                anchors.fill: parent
                z: 4
                visible: sheet.visible && sheet.drawHere
                enabled: sheet.visible && sheet.drawHere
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
                highlighter: win.highlighterMode
                shapeMode: win.shapeMode
                shapeKind: win.drawShape
                penColor: win.penColor
                penWidth: win.penWidth
                highlighterColor: win.highlighterColor
                highlighterWidth: win.highlighterWidth
                eraserWidth: win.eraserWidth
            }
        }
    }

    // Only the outer edge of a sheet turns the page; the gutter is quiet.
    component TurnZone: MouseArea {
        id: zone
        property int delta: 1
        // Grab the page edge and pull: the page follows the hand. A plain
        // click still turns it.
        property real pressX: 0
        property real lastX: 0
        property real lastTime: 0
        property real velocity: 0
        property bool pulling: false
        property bool pulled_: false
        width: 30
        anchors.top: paper.top
        anchors.bottom: paper.bottom
        anchors.topMargin: 80
        anchors.bottomMargin: 80
        z: 7
        enabled: !win.drawMode && win.stickerGlyph === "" && !win.placeTextMode && win.selectedKind === ""
        hoverEnabled: true
        preventStealing: true
        cursorShape: pulling ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        function pulled(mouseX) {
            const along = delta > 0 ? pressX - mouseX : mouseX - pressX
            return along / (sheet.width * 0.85)
        }
        onPressed: function(mouse) {
            pressX = mouse.x
            lastX = mouse.x
            lastTime = Date.now()
            velocity = 0
            pulling = false
            pulled_ = false
        }
        onPositionChanged: function(mouse) {
            if (!pressed)
                return
            const now = Date.now()
            const dt = Math.max(1, now - lastTime)
            const stepAlong = delta > 0 ? lastX - mouse.x : mouse.x - lastX
            if (dt < 120)
                velocity = stepAlong / dt
            lastX = mouse.x
            lastTime = now
            if (!pulling && pulled(mouse.x) * sheet.width > 10 && win.pageTurnEnabled)
                pulling = pulled_ = win.startPull(delta)
            if (pulling)
                win.pullTo(pulled(mouse.x))
        }
        onReleased: function(mouse) {
            if (pulling) {
                // Let go past a third of the way, or with a quick flick, and it turns.
                const dist = pulled(mouse.x)
                const flick = (Date.now() - lastTime < 120) && velocity > 0.35 && dist > 0.06
                win.releasePull(dist > 0.28 || flick)
                pulling = false
            }
        }
        onCanceled: {
            if (pulling)
                win.releasePull(false)
            pulling = false
        }
        onClicked: {
            if (!pulled_)
                sheet.turn(delta)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 28
            height: 28
            radius: 14
            color: win.darkPage ? "#2a2a2e" : "#ffffff"
            border.color: win.pageBorder
            opacity: zone.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Icon {
                anchors.centerIn: parent
                name: zone.delta < 0 ? "chevron-left" : "chevron-right"
                size: 16
                color: win.inkSoft
            }
        }
    }
    TurnZone {
        anchors.left: paper.left
        anchors.leftMargin: sheet.side === "single" ? 22 : 2
        visible: sheet.side === "left" || sheet.side === "single"
        delta: -1
    }
    TurnZone {
        anchors.right: paper.right
        anchors.rightMargin: 2
        visible: sheet.side !== "left"
        delta: 1
    }

    ParallelAnimation {
        id: flip
        NumberAnimation {
            target: pageSurface
            property: "opacity"
            from: 0.35
            to: 1
            duration: 260
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: flipShift
            property: "x"
            from: 16
            to: 0
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    onVisibleChanged: if (visible) syncPhotoObstacles()

    Connections {
        target: backend
        function onPageChanged() { drawingCanvas.load(); sheet.syncPhotoObstacles() }
        function onImagesChanged() { sheet.syncPhotoObstacles() }
        function onDateChanged() { if (!win.turning) flip.start() }
    }
}
