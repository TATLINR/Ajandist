import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// The tool row above the page. Writing tools by default; while drawing, the
// same row turns into the pen, colours, size and history.
Rectangle {
    id: bar

    implicitWidth: Math.min(content.implicitWidth + 8, parent ? parent.width : content.implicitWidth + 8)
    width: implicitWidth
    height: 44
    color: "transparent"
    clip: true


    component Divider: Rectangle {
        Layout.preferredWidth: 1
        Layout.preferredHeight: 22
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        color: ui.border
    }

    component Pill: IconButton {
        implicitHeight: 34
        background: Rectangle {
            radius: 17
            color: parent.checked ? Qt.alpha(theme.accent, 0.18)
                 : parent.down ? ui.pressed
                 : parent.hovered ? ui.hover : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
    }

    Flickable {
        id: barFlick
        anchors.fill: parent
        contentWidth: content.implicitWidth + 8
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width
        clip: true

    RowLayout {
        id: content
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        // ── Writing tools ──────────────────────────────────────────────
        Repeater {
            model: win.drawMode ? [] : (win.spread ? win.shapeTypes : win.pageTypes)
            delegate: Pill {
                iconName: modelData
                checked: backend.pageType === modelData
                         || (win.spread && modelData === "blank" && win.shapeTypes.indexOf(backend.pageType) < 0)
                tip: (win.spread ? qsTr("Notes page") + ": " : qsTr("Page") + ": ")
                     + win.pageTypeNames[win.pageTypes.indexOf(modelData)]
                onClicked: backend.setPageType(modelData)
            }
        }

        Divider { visible: !win.drawMode }

        // Style picker: each name is shown in its own typeface.
        AbstractButton {
            id: styleButton
            visible: !win.drawMode
            implicitHeight: 34
            implicitWidth: styleRow.implicitWidth + 24
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            ToolTip.visible: hovered && !stylePopup.opened
            ToolTip.delay: 500
            ToolTip.text: qsTr("Writing style")
            onClicked: {
                win.captureNoteSelection()
                stylePopup.opened ? stylePopup.close() : stylePopup.open()
            }
            background: Rectangle {
                radius: 17
                color: stylePopup.opened ? ui.pressed : styleButton.hovered ? ui.hover : "transparent"
            }
            contentItem: Item {
                Row {
                    id: styleRow
                    anchors.centerIn: parent
                    spacing: 6
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Aa"
                        font.family: win.textFont
                        font.pixelSize: 17
                        color: ui.text
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !win.compact
                        text: win.styleNames[Math.max(0, win.styleIds.indexOf(backend.fontStyle))]
                        font.pixelSize: 13
                        color: ui.textBody
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevron-down"
                        size: 13
                        color: ui.textMuted
                    }
                }
            }

            Popup {
                id: stylePopup
                objectName: "stylePopup"
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                y: parent.height + 10
                x: 0
                width: 304
                padding: 8
                background: Rectangle {
                    radius: ui.radius
                    color: ui.overlay
                    border.color: ui.borderStrong
                }
                contentItem: Column {
                    spacing: 2
                    Text {
                        leftPadding: 10
                        topPadding: 4
                        bottomPadding: 6
                        text: win.colorSelTarget ? qsTr("Style the selection") : qsTr("Writing style")
                        color: ui.textMuted
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: win.styleIds
                        delegate: AbstractButton {
                            id: styleOption
                            readonly property bool current: backend.fontStyle === modelData
                            width: 288
                            height: 56
                            hoverEnabled: true
                            onClicked: {
                                win.applyNoteStyle(modelData)
                                stylePopup.close()
                            }
                            background: Rectangle {
                                radius: ui.radiusSm
                                color: styleOption.current ? Qt.alpha(theme.accent, 0.14)
                                     : styleOption.hovered ? ui.hover : "transparent"
                            }
                            contentItem: RowLayout {
                                spacing: 12
                                // A sample in the style itself, on a scrap of paper.
                                Rectangle {
                                    Layout.leftMargin: 8
                                    Layout.preferredWidth: 44
                                    Layout.preferredHeight: 40
                                    radius: 6
                                    color: win.paper
                                    Text {
                                        anchors.centerIn: parent
                                        text: "Aa"
                                        color: win.ink
                                        font.family: win.fontFor(modelData)
                                        font.pixelSize: 20
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        text: win.styleNames[index]
                                        color: ui.text
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: qsTr("Today is a good day to start.")
                                        color: ui.textMuted
                                        font.family: win.fontFor(modelData)
                                        font.pixelSize: 14
                                        elide: Text.ElideRight
                                    }
                                }
                                Icon {
                                    Layout.rightMargin: 10
                                    visible: styleOption.current
                                    name: "check"
                                    size: 16
                                    color: theme.accent
                                }
                            }
                        }
                    }
                }
            }
        }

        // Size stepper.
        Pill {
            visible: !win.drawMode
            implicitWidth: 30
            label: "−"
            enabled: backend.fontSize > 11
            tip: qsTr("Smaller text")
            onClicked: backend.setFontSize(backend.fontSize - 1)
        }
        Text {
            visible: !win.drawMode
            objectName: "sizeValue"
            text: backend.fontSize
            color: ui.text
            font.pixelSize: 13
            font.weight: Font.Medium
            horizontalAlignment: Text.AlignHCenter
            Layout.preferredWidth: 22
        }
        Pill {
            visible: !win.drawMode
            implicitWidth: 30
            label: "+"
            enabled: backend.fontSize < 24
            tip: qsTr("Larger text")
            onClicked: backend.setFontSize(backend.fontSize + 1)
        }

        // Ink colour: a selection gets the colour, otherwise the whole page.
        AbstractButton {
            id: colorButton
            visible: !win.drawMode
            implicitWidth: 34
            implicitHeight: 34
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            ToolTip.visible: hovered && !colorPopup.opened
            ToolTip.delay: 500
            ToolTip.text: qsTr("Text colour")
            onClicked: {
                // Capture the selection now, before focus moves to the popup.
                win.captureNoteSelection()
                colorPopup.opened ? colorPopup.close() : colorPopup.open()
            }
            background: Rectangle {
                radius: 17
                color: colorPopup.opened ? ui.pressed : colorButton.hovered ? ui.hover : "transparent"
            }
            contentItem: Item {
                Rectangle {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 9
                    color: win.textColor
                    border.color: Qt.rgba(1, 1, 1, 0.35)
                    border.width: 1
                }
            }

            Popup {
                id: colorPopup
                objectName: "colorPopup"
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                y: parent.height + 10
                x: (parent.width - width) / 2
                padding: 8
                background: Rectangle {
                    radius: ui.radius
                    color: ui.overlay
                    border.color: ui.borderStrong
                }
                contentItem: Column {
                    spacing: 8
                    Text {
                        text: win.colorSelTarget ? qsTr("Colour the selection") : qsTr("Page ink")
                        color: ui.textMuted
                        font.pixelSize: 11
                    }
                    Row {
                        spacing: 6
                        Repeater {
                            model: [""].concat(win.inkColors)
                            delegate: AbstractButton {
                                width: 26
                                height: 26
                                hoverEnabled: true
                                ToolTip.visible: hovered && modelData === ""
                                ToolTip.text: qsTr("Auto")
                                onClicked: {
                                    win.applyNoteColor(modelData)
                                    colorPopup.close()
                                }
                                background: Rectangle {
                                    radius: 13
                                    color: modelData === "" ? win.ink : modelData
                                    border.width: backend.textColor === modelData ? 2 : 1
                                    border.color: backend.textColor === modelData ? theme.accent : Qt.rgba(1, 1, 1, 0.25)
                                    scale: parent.hovered ? 1.12 : 1
                                    Behavior on scale { NumberAnimation { duration: 100 } }
                                    Text {
                                        anchors.centerIn: parent
                                        visible: modelData === ""
                                        text: "A"
                                        color: win.paper
                                        font.pixelSize: 12
                                        font.bold: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Pill {
            visible: !win.drawMode
            iconName: "bullet-list"
            checked: win.onBulletLine
            tip: qsTr("Bullet list") + "  (Ctrl+L)"
            onClicked: win.toggleNotesBullet()
        }
        Pill {
            visible: !win.drawMode
            iconName: "type"
            checked: win.placeTextMode
            tip: qsTr("Add text anywhere")
            onClicked: win.placeTextMode = !win.placeTextMode
        }

        Divider { visible: !win.drawMode }

        Pill {
            id: stickerButton
            visible: !win.drawMode
            iconName: "smile"
            checked: stickerPopup.opened || win.stickerGlyph !== ""
            tip: qsTr("Stickers")
            onClicked: stickerPopup.opened ? stickerPopup.close() : stickerPopup.open()

            StickerPopup {
                id: stickerPopup
                y: parent.height + 10
                x: (parent.width - width) / 2
            }
        }
        Pill {
            visible: !win.drawMode
            iconName: "image"
            tip: qsTr("Add a picture")
            onClicked: imageDialog.open()

            FileDialog {
                id: imageDialog
                title: qsTr("Add a picture")
                nameFilters: [qsTr("Pictures") + " (*.png *.jpg *.jpeg *.gif *.webp *.bmp)"]
                onAccepted: win.addPhotoAuto(selectedFile)
            }
        }
        Pill {
            visible: !win.drawMode
            iconName: "pen"
            label: win.compact ? "" : qsTr("Draw")
            tip: qsTr("Draw") + "  (Ctrl+D)"
            onClicked: win.startDrawing(true)
        }

        // ── Drawing tools ──────────────────────────────────────────────
        Pill {
            visible: win.drawMode
            iconName: "pen"
            checked: win.drawTool === "pen"
            tip: qsTr("Pen")
            onClicked: win.drawTool = "pen"
        }
        Pill {
            visible: win.drawMode
            iconName: "highlighter"
            checked: win.highlighterMode
            tip: qsTr("Highlighter") + "  (Ctrl+H)"
            onClicked: win.drawTool = "highlighter"
        }
        Pill {
            id: shapeButton
            visible: win.drawMode
            iconName: "shape-" + win.drawShape
            checked: win.shapeMode || shapePopup.opened
            tip: qsTr("Shapes")
            onClicked: shapePopup.opened ? shapePopup.close() : shapePopup.open()

            Popup {
                id: shapePopup
                objectName: "shapePopup"
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                y: parent.height + 10
                x: (parent.width - width) / 2
                padding: 8
                background: Rectangle {
                    radius: ui.radius
                    color: ui.overlay
                    border.color: ui.borderStrong
                }
                contentItem: Column {
                    spacing: 8
                    Text {
                        text: qsTr("Shapes")
                        color: ui.textMuted
                        font.pixelSize: 11
                    }
                    Grid {
                        columns: 3
                        spacing: 4
                        Repeater {
                            model: win.shapeKinds
                            delegate: AbstractButton {
                                id: shapeOption
                                readonly property bool picked: win.shapeMode && win.drawShape === modelData
                                width: 78
                                height: 54
                                hoverEnabled: true
                                onClicked: {
                                    win.drawShape = modelData
                                    win.drawTool = "shape"
                                    shapePopup.close()
                                }
                                background: Rectangle {
                                    radius: ui.radiusSm
                                    color: shapeOption.picked ? Qt.alpha(theme.accent, 0.18)
                                         : shapeOption.hovered ? ui.hover : "transparent"
                                    border.width: shapeOption.picked ? 1 : 0
                                    border.color: theme.accent
                                }
                                contentItem: Column {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Icon {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        name: "shape-" + modelData
                                        size: 20
                                        color: shapeOption.picked ? theme.accent : ui.text
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: win.shapeNames[index]
                                        color: ui.textBody
                                        font.pixelSize: 11
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Pill {
            visible: win.drawMode
            iconName: "eraser"
            checked: win.eraserMode
            tip: qsTr("Eraser") + "  (Ctrl+E)"
            onClicked: win.drawTool = "eraser"
        }

        Divider { visible: win.drawMode }

        Repeater {
            model: !win.drawMode || win.compact ? []
                 : win.highlighterMode ? win.highlighterColors
                 : win.quickPenColors
            delegate: AbstractButton {
                objectName: win.highlighterMode ? "highlighterColorSwatch" : "penColorSwatch"
                implicitWidth: 24
                implicitHeight: 34
                hoverEnabled: true
                onClicked: {
                    if (win.highlighterMode) {
                        win.highlighterColor = modelData
                    } else {
                        win.penColor = modelData
                        if (win.eraserMode)
                            win.drawTool = "pen"
                    }
                }
                contentItem: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        readonly property bool picked: win.highlighterMode
                            ? win.highlighterColor === modelData
                            : (win.penColor === modelData && !win.eraserMode)
                        width: picked ? 20 : 16
                        height: width
                        radius: width / 2
                        color: modelData
                        border.width: picked ? 2 : 1
                        border.color: picked ? theme.accent
                                    : modelData === "#ffffff" ? Qt.rgba(0, 0, 0, 0.35)
                                    : Qt.rgba(1, 1, 1, 0.28)
                        Behavior on width { NumberAnimation { duration: 100 } }
                    }
                }
            }
        }

        // Full colour palette popup (all 14 pen colours including black & white,
        // or all 6 highlighter colours on compact windows).
        AbstractButton {
            id: drawPaletteButton
            visible: win.drawMode && (!win.highlighterMode || win.compact)
            implicitWidth: 34
            implicitHeight: 34
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            ToolTip.visible: hovered && !drawColorPopup.opened
            ToolTip.delay: 500
            ToolTip.text: qsTr("More colours")
            onClicked: drawColorPopup.opened ? drawColorPopup.close() : drawColorPopup.open()
            background: Rectangle {
                radius: 17
                readonly property bool extraPicked: !win.highlighterMode && !win.eraserMode
                    && win.quickPenColors.indexOf(win.penColor) < 0
                color: drawColorPopup.opened ? ui.pressed
                     : extraPicked ? Qt.alpha(theme.accent, 0.18)
                     : drawPaletteButton.hovered ? ui.hover : "transparent"
            }
            contentItem: Item {
                Rectangle {
                    visible: win.compact || (!win.highlighterMode && !win.eraserMode
                                             && win.quickPenColors.indexOf(win.penColor) < 0)
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 9
                    color: win.highlighterMode ? win.highlighterColor : win.penColor
                    border.width: 1.5
                    border.color: theme.accent
                }
                Icon {
                    visible: !win.compact && (win.highlighterMode || win.eraserMode
                                              || win.quickPenColors.indexOf(win.penColor) >= 0)
                    anchors.centerIn: parent
                    name: "palette"
                    size: 18
                    color: drawColorPopup.opened ? theme.accent : ui.textBody
                }
            }

            Popup {
                id: drawColorPopup
                objectName: "drawColorPopup"
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                y: parent.height + 10
                x: (parent.width - width) / 2
                padding: 10
                background: Rectangle {
                    radius: ui.radius
                    color: ui.overlay
                    border.color: ui.borderStrong
                }
                contentItem: Column {
                    spacing: 8
                    Text {
                        text: win.highlighterMode ? qsTr("Highlighter colours") : qsTr("Pen colours")
                        color: ui.textMuted
                        font.pixelSize: 11
                    }
                    Grid {
                        columns: win.highlighterMode ? 6 : 7
                        spacing: 6
                        Repeater {
                            model: win.highlighterMode ? win.highlighterColors : win.penColors
                            delegate: AbstractButton {
                                width: 26
                                height: 26
                                hoverEnabled: true
                                onClicked: {
                                    if (win.highlighterMode) {
                                        win.highlighterColor = modelData
                                    } else {
                                        win.penColor = modelData
                                        if (win.eraserMode)
                                            win.drawTool = "pen"
                                    }
                                    drawColorPopup.close()
                                }
                                background: Rectangle {
                                    readonly property bool picked: win.highlighterMode
                                        ? win.highlighterColor === modelData
                                        : (win.penColor === modelData && !win.eraserMode)
                                    radius: 13
                                    color: modelData
                                    border.width: picked ? 2 : 1
                                    border.color: picked ? theme.accent
                                                : modelData === "#ffffff" ? Qt.rgba(0, 0, 0, 0.35)
                                                : Qt.rgba(1, 1, 1, 0.28)
                                    scale: parent.hovered ? 1.12 : 1
                                    Behavior on scale { NumberAnimation { duration: 100 } }
                                }
                            }
                        }
                    }
                }
            }
        }

        Divider { visible: win.drawMode }

        // Thickness for whichever tool is active, with a live preview dot.
        Slider {
            id: sizeSlider
            visible: win.drawMode
            Layout.preferredWidth: win.compact ? 80 : 110
            from: win.eraserMode ? 6 : win.highlighterMode ? 8 : 1
            to: win.eraserMode ? 48 : win.highlighterMode ? 40 : 24
            stepSize: win.eraserMode || win.highlighterMode ? 2 : 1
            value: win.eraserMode ? win.eraserWidth
                 : win.highlighterMode ? win.highlighterWidth
                 : win.penWidth
            onMoved: {
                if (win.eraserMode)
                    win.eraserWidth = value
                else if (win.highlighterMode)
                    win.highlighterWidth = value
                else
                    win.penWidth = value
            }
            ToolTip.visible: hovered || pressed
            ToolTip.text: (win.eraserMode ? qsTr("Eraser size")
                         : win.highlighterMode ? qsTr("Highlighter size")
                         : qsTr("Pen size")) + ": " + value
        }
        Item {
            visible: win.drawMode
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            Rectangle {
                anchors.centerIn: parent
                readonly property real size: Math.max(4, Math.min(24,
                    win.eraserMode ? win.eraserWidth / 2
                    : win.highlighterMode ? win.highlighterWidth * 0.55
                    : win.penWidth))
                width: size
                height: size
                radius: win.eraserMode || win.highlighterMode ? 3 : size / 2
                color: win.eraserMode ? "transparent"
                     : win.highlighterMode ? Qt.alpha(win.highlighterColor, 0.55)
                     : win.penColor
                border.color: win.eraserMode ? ui.text
                            : win.highlighterMode ? win.highlighterColor
                            : Qt.rgba(1, 1, 1, 0.35)
                border.width: 1
            }
        }

        Divider { visible: win.drawMode }

        Pill { visible: win.drawMode; iconName: "undo"; tip: qsTr("Undo") + "  (Ctrl+Z)"; onClicked: activeCanvas.undo() }
        Pill { visible: win.drawMode; iconName: "redo"; tip: qsTr("Redo") + "  (Ctrl+Shift+Z)"; onClicked: activeCanvas.redo() }
        Pill { visible: win.drawMode; iconName: "trash"; danger: true; tip: qsTr("Clear drawing"); onClicked: activeCanvas.clear() }

        Divider { visible: win.drawMode }

        Pill {
            visible: win.drawMode
            iconName: "check"
            label: qsTr("Done")
            tint: theme.accent
            tip: "Esc"
            onClicked: win.startDrawing(false)
        }
    }
    }
}
