import QtQuick
import QtQuick.Controls

// Something placed on a page: a note card, a sticker or a picture. A click
// selects it; a selected object keeps its frame, corner handles, optional
// 360° rotation handle and toolbar until empty paper is clicked. Drag moves
// it, any corner resizes it, Delete removes it.
Item {
    id: object

    required property string kind
    required property int objectIndex
    required property Item pageLayer
    property real xFraction: 0.5
    property real yFraction: 0.5
    property real liveWidth: 100
    property real aspect: 1          // height / width
    property real minimumWidth: 30
    property real maximumWidth: pageLayer.width
    property bool rotatable: false
    property real liveRotation: 0
    property bool editing: false     // a note being written on lets clicks through
    property Component tools: null   // extra toolbar buttons, before remove
    property string removeTip: qsTr("Remove")
    default property alias content: holder.data

    signal moved(real x, real y)
    signal resized(real width)
    signal rotated(real angle)
    signal removeRequested()
    signal tapped(real x, real y, bool wasSelected)

    readonly property bool selected: win.selectedKind === kind && win.selectedIndex === objectIndex
    readonly property bool active: pageLayer.visible && pageLayer.enabled
    readonly property bool usable: active && !win.drawMode && win.stickerGlyph === "" && !win.placeTextMode

    // Axis-aligned bounding box accounting for 360° rotation.
    readonly property real rotRad: rotation * Math.PI / 180
    readonly property real bboxWidth: Math.abs(width * Math.cos(rotRad)) + Math.abs(height * Math.sin(rotRad))
    readonly property real bboxHeight: Math.abs(width * Math.sin(rotRad)) + Math.abs(height * Math.cos(rotRad))
    readonly property real bboxLeft: x + width / 2 - bboxWidth / 2
    readonly property real bboxTop: y + height / 2 - bboxHeight / 2

    // The selection follows kind and index, so it survives the page model
    // rebuilding its delegates after a move, resize or rotate.
    onSelectedChanged: if (selected && active) win.selectedItem = object
    onActiveChanged: if (selected && active) win.selectedItem = object
    Component.onCompleted: if (selected && active) win.selectedItem = object

    function hitScene(point) {
        const a = mapFromItem(null, point.x, point.y)
        if (a.x >= -16 && a.y >= -16 && a.x <= width + 16 && a.y <= height + 44)
            return true
        if (!toolbar.visible)
            return false
        const b = toolbar.mapFromItem(null, point.x, point.y)
        return b.x >= 0 && b.y >= 0 && b.x <= toolbar.width && b.y <= toolbar.height
    }

    width: liveWidth
    height: liveWidth * aspect
    rotation: liveRotation
    x: Math.max(0, Math.min(pageLayer.width - width, xFraction * pageLayer.width - width / 2))
    y: Math.max(0, Math.min(pageLayer.height - height, yFraction * pageLayer.height - height / 2))
    z: selected ? 5 : 1

    Item {
        id: holder
        anchors.fill: parent
    }

    MouseArea {
        id: moveArea
        anchors.fill: parent
        enabled: object.usable && !object.editing
        hoverEnabled: true
        preventStealing: true
        cursorShape: pressed && drag.active ? Qt.ClosedHandCursor
                   : object.selected && object.kind === "note" ? Qt.IBeamCursor : Qt.OpenHandCursor
        drag.target: object
        drag.threshold: 4
        drag.minimumX: 0
        drag.maximumX: Math.max(0, object.pageLayer.width - object.width)
        drag.minimumY: 0
        drag.maximumY: Math.max(0, object.pageLayer.height - object.height)
        property bool wasSelected: false
        property bool movedDuringDrag: false
        property real pressObjX: 0
        property real pressObjY: 0
        function commitMove() {
            if (!object.pageLayer.width || !object.pageLayer.height)
                return
            const moved = movedDuringDrag
                || Math.abs(object.x - pressObjX) > 2
                || Math.abs(object.y - pressObjY) > 2
            movedDuringDrag = false
            if (moved)
                object.moved((object.x + object.width / 2) / object.pageLayer.width,
                             (object.y + object.height / 2) / object.pageLayer.height)
        }
        drag.onActiveChanged: if (drag.active) movedDuringDrag = true
        onPressed: {
            wasSelected = object.selected
            movedDuringDrag = false
            pressObjX = object.x
            pressObjY = object.y
            win.selectObject(object.kind, object.objectIndex)
        }
        onReleased: commitMove()
        onCanceled: commitMove()
        onClicked: function(mouse) {
            if (!movedDuringDrag && Math.abs(object.x - pressObjX) <= 2 && Math.abs(object.y - pressObjY) <= 2)
                object.tapped(mouse.x, mouse.y, wasSelected)
        }
    }

    // Frame, corner handles and 360° rotate handle follow the object's rotation
    // above every layer of the page.
    Item {
        id: chrome
        parent: object.pageLayer.parent
        x: object.pageLayer.x + object.x
        y: object.pageLayer.y + object.y
        width: object.width
        height: object.height
        rotation: object.rotation
        z: 40
        visible: object.pageLayer.visible && object.usable
                 && (object.selected || moveArea.containsMouse)

        // Frame: faint on hover, accent when selected.
        Rectangle {
            anchors.fill: parent
            anchors.margins: -5
            radius: 4
            color: "transparent"
            border.width: object.selected ? 1.5 : 1
            border.color: object.selected ? theme.accent : Qt.alpha(theme.accent, 0.45)
        }

        // Corner handles: dragging any of them scales around the centre.
        Repeater {
            model: object.selected ? 4 : 0
            delegate: Rectangle {
                id: handle
                readonly property int sx: index % 2 ? 1 : -1
                readonly property int sy: index < 2 ? -1 : 1
                width: 14
                height: 14
                radius: 7
                x: (sx < 0 ? -5 : object.width + 5) - width / 2
                y: (sy < 0 ? -5 : object.height + 5) - height / 2
                color: "#ffffff"
                border.color: theme.accent
                border.width: 2
                MouseArea {
                    objectName: "resizeHandle"
                    anchors.fill: parent
                    anchors.margins: -7
                    preventStealing: true
                    cursorShape: handle.sx === handle.sy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    property real startDistance: 1
                    property real startWidth: 0
                    property real startCx: 0
                    property real startCy: 0
                    function distanceFrom(cx, cy, mouse) {
                        const p = mapToItem(object.pageLayer, mouse.x, mouse.y)
                        return Math.max(1, Math.hypot(p.x - cx, p.y - cy))
                    }
                    onPressed: function(mouse) {
                        startCx = object.x + object.width / 2
                        startCy = object.y + object.height / 2
                        startDistance = distanceFrom(startCx, startCy, mouse)
                        startWidth = object.liveWidth
                    }
                    onPositionChanged: function(mouse) {
                        if (pressed)
                            object.liveWidth = Math.max(object.minimumWidth, Math.min(object.maximumWidth,
                                                        startWidth * distanceFrom(startCx, startCy, mouse) / startDistance))
                    }
                    onReleased: object.resized(object.liveWidth)
                    onCanceled: object.resized(object.liveWidth)
                }
            }
        }

        // 360° rotation stem + handle on the opposite side of the toolbar,
        // staying inside the page even when the photo sits near the bottom.
        readonly property bool rotateAtTop: (object.y + object.height + 48 > object.pageLayer.height)
                                            && (object.y >= 48)
        Rectangle {
            visible: object.rotatable && object.selected
            x: object.width / 2 - 1
            y: chrome.rotateAtTop ? -21 : object.height + 5
            width: 2
            height: 16
            color: theme.accent
        }
        Rectangle {
            id: rotateKnob
            visible: object.rotatable && object.selected
            width: 24
            height: 24
            radius: 12
            x: object.width / 2 - width / 2
            y: chrome.rotateAtTop ? -44 : object.height + 20
            color: rotateArea.pressed ? theme.accent : "#ffffff"
            border.color: theme.accent
            border.width: 2
            Icon {
                anchors.centerIn: parent
                name: "rotate"
                size: 13
                color: rotateArea.pressed ? theme.accentForeground : "#1d1c22"
            }
            MouseArea {
                id: rotateArea
                objectName: "rotateHandle"
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                ToolTip.visible: containsMouse && !pressed
                ToolTip.delay: 300
                ToolTip.text: qsTr("Drag to rotate 360° (double-click to reset)")
                property real startAngle: 0
                property real startRotation: 0
                property real centerX: 0
                property real centerY: 0
                function angleOf(mouse) {
                    const p = mapToItem(object.pageLayer, mouse.x, mouse.y)
                    return Math.atan2(p.y - centerY, p.x - centerX) * 180 / Math.PI
                }
                onPressed: function(mouse) {
                    centerX = object.x + object.width / 2
                    centerY = object.y + object.height / 2
                    startAngle = angleOf(mouse)
                    startRotation = object.liveRotation
                }
                onPositionChanged: function(mouse) {
                    if (!pressed)
                        return
                    let deg = (startRotation + (angleOf(mouse) - startAngle)) % 360
                    if (deg < 0)
                        deg += 360
                    // Gentle magnetic snap near right angles so straightening is effortless.
                    const snaps = [0, 90, 180, 270, 360]
                    for (let i = 0; i < snaps.length; ++i) {
                        if (Math.abs(deg - snaps[i]) <= 3) {
                            deg = snaps[i] % 360
                            break
                        }
                    }
                    object.liveRotation = Math.round(deg * 10) / 10
                }
                onReleased: object.rotated(object.liveRotation)
                onCanceled: object.rotated(object.liveRotation)
                onDoubleClicked: {
                    object.liveRotation = 0
                    object.rotated(0)
                }
            }
            // Live angle badge while rotating.
            Rectangle {
                visible: rotateArea.pressed
                rotation: -object.rotation
                x: parent.width + 8
                anchors.verticalCenter: parent.verticalCenter
                width: degText.implicitWidth + 12
                height: 22
                radius: 11
                color: "#1d1c22"
                border.color: Qt.rgba(1, 1, 1, 0.14)
                Text {
                    id: degText
                    anchors.centerIn: parent
                    text: Math.round(object.liveRotation) + "°"
                    color: "#ffffff"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }
        }
    }

    // Floating toolbar lives upright above (or below) the object's rotated
    // bounding box, always inside the page edges and clear of the rotate handle.
    Rectangle {
        id: toolbar
        objectName: "objectToolbar"
        parent: object.pageLayer.parent
        z: 42
        visible: object.pageLayer.visible && object.usable && object.selected
        readonly property real centerX: object.pageLayer.x + object.x + object.width / 2
        readonly property real topEdge: object.pageLayer.y + object.bboxTop
        readonly property real bottomEdge: object.pageLayer.y + object.bboxTop + object.bboxHeight
        x: Math.max(object.pageLayer.x + 4,
                    Math.min(object.pageLayer.x + object.pageLayer.width - width - 4,
                             centerX - width / 2))
        y: {
            const above = topEdge - height - 14
            const below = bottomEdge + (object.rotatable && !chrome.rotateAtTop ? 50 : 14)
            const maxY = Math.max(4, object.pageLayer.y + object.pageLayer.height - height - 4)
            if (!chrome.rotateAtTop && above >= 4)
                return above
            if (below <= maxY)
                return below
            return Math.max(4, Math.min(maxY, above))
        }
        width: row.implicitWidth + 8
        height: 38
        radius: 10
        color: "#1d1c22"
        border.color: Qt.rgba(1, 1, 1, 0.08)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 2
            Loader {
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: object.tools
                active: object.tools !== null
            }
            Rectangle {
                visible: object.tools !== null
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 20
                color: Qt.rgba(1, 1, 1, 0.14)
            }
            ToolbarButton {
                objectName: "removeObject"
                iconName: "trash"
                tip: object.removeTip
                danger: true
                onClicked: {
                    win.clearSelection()
                    object.removeRequested()
                }
            }
        }
    }
}
