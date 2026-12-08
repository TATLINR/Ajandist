import QtQuick
import QtQuick.Controls

// Something placed on a page: a note card, a sticker or a picture. A click
// selects it; a selected object keeps its frame, corner handles and toolbar
// until something else is clicked, so the buttons never slip away from the
// mouse. Drag moves it, any corner resizes it, Delete removes it.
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
    property bool editing: false     // a note being written on lets clicks through
    property Component tools: null   // extra toolbar buttons, before remove
    property string removeTip: qsTr("Remove")
    default property alias content: holder.data

    signal moved(real x, real y)
    signal resized(real width)
    signal removeRequested()
    signal tapped(real x, real y, bool wasSelected)

    readonly property bool selected: win.selectedKind === kind && win.selectedIndex === objectIndex
    readonly property bool usable: !win.drawMode && win.stickerGlyph === ""

    // The selection follows kind and index, so it survives the page model
    // rebuilding its delegates after a move or resize.
    onSelectedChanged: if (selected) win.selectedItem = object
    Component.onCompleted: if (selected) win.selectedItem = object

    // Whether a click at this scene point belongs to the object: on it, near
    // its edge (the handles) or on its toolbar.
    function hitScene(point) {
        const a = mapFromItem(null, point.x, point.y)
        if (a.x >= -16 && a.y >= -16 && a.x <= width + 16 && a.y <= height + 16)
            return true
        if (!toolbar.visible)
            return false
        const b = toolbar.mapFromItem(null, point.x, point.y)
        return b.x >= 0 && b.y >= 0 && b.x <= toolbar.width && b.y <= toolbar.height
    }

    width: liveWidth
    height: liveWidth * aspect
    x: xFraction * pageLayer.width - width / 2
    y: yFraction * pageLayer.height - height / 2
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
        cursorShape: pressed && drag.active ? Qt.ClosedHandCursor
                   : object.selected && object.kind === "note" ? Qt.IBeamCursor : Qt.OpenHandCursor
        drag.target: object
        drag.threshold: 4
        property bool wasSelected: false
        onPressed: {
            wasSelected = object.selected
            win.selectObject(object.kind, object.objectIndex)
        }
        onReleased: {
            if (drag.active)
                object.moved((object.x + object.width / 2) / object.pageLayer.width,
                             (object.y + object.height / 2) / object.pageLayer.height)
        }
        onClicked: function(mouse) {
            object.tapped(mouse.x, mouse.y, wasSelected)
        }
    }

    // Frame, handles and toolbar follow the object but live above every
    // layer of the page, so a sticker on top never covers the buttons.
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
                    anchors.fill: parent
                    anchors.margins: -7
                    cursorShape: handle.sx === handle.sy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    property real startDistance: 1
                    property real startWidth: 0
                    function distance(mouse) {
                        const p = mapToItem(object.pageLayer, mouse.x, mouse.y)
                        const cx = object.x + object.width / 2, cy = object.y + object.height / 2
                        return Math.max(1, Math.hypot(p.x - cx, p.y - cy))
                    }
                    onPressed: function(mouse) {
                        startDistance = distance(mouse)
                        startWidth = object.liveWidth
                    }
                    onPositionChanged: function(mouse) {
                        if (pressed)
                            object.liveWidth = Math.max(object.minimumWidth, Math.min(object.maximumWidth,
                                                        startWidth * distance(mouse) / startDistance))
                    }
                    onReleased: object.resized(object.liveWidth)
                }
            }
        }

        // Toolbar above the object (below it near the top of the page). It does
        // not turn with a tilted card.
        Rectangle {
            id: toolbar
            objectName: "objectToolbar"
            visible: object.selected
            rotation: -object.rotation
            anchors.horizontalCenter: parent.horizontalCenter
            y: object.y > height + 24 ? -height - 16 : object.height + 16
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
}
