import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// The tool row above the page. Writing tools by default; while drawing, the
// same row turns into the pen, colours, size and history.
Rectangle {
    id: bar

    implicitWidth: Math.min(content.implicitWidth, parent.width)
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

    RowLayout {
        id: content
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
            onClicked: stylePopup.opened ? stylePopup.close() : stylePopup.open()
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
                        text: qsTr("Writing style")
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
                                backend.setFontStyle(modelData)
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
                onAccepted: {
                    win.startDrawing(false)
                    backend.addImage(selectedFile, 0.5, 0.35)
                }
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
            checked: !win.eraserMode
            tip: qsTr("Pen")
            onClicked: win.eraserMode = false
        }
        Pill {
            visible: win.drawMode
            iconName: "eraser"
            checked: win.eraserMode
            tip: qsTr("Eraser") + "  (Ctrl+E)"
            onClicked: win.eraserMode = true
        }

        Divider { visible: win.drawMode }

        Repeater {
            model: win.drawMode ? win.inkColors.slice(1) : []
            delegate: AbstractButton {
                objectName: "penColorSwatch"
                implicitWidth: 26
                implicitHeight: 34
                hoverEnabled: true
                onClicked: {
                    win.penColor = modelData
                    win.eraserMode = false
                }
                contentItem: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        readonly property bool picked: win.penColor === modelData && !win.eraserMode
                        width: picked ? 22 : 18
                        height: width
                        radius: width / 2
                        color: modelData
                        border.width: picked ? 2 : 0
                        border.color: ui.text
                        Behavior on width { NumberAnimation { duration: 100 } }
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
            from: win.eraserMode ? 6 : 1
            to: win.eraserMode ? 48 : 24
            stepSize: win.eraserMode ? 2 : 1
            value: win.eraserMode ? win.eraserWidth : win.penWidth
            onMoved: {
                if (win.eraserMode)
                    win.eraserWidth = value
                else
                    win.penWidth = value
            }
            ToolTip.visible: hovered || pressed
            ToolTip.text: (win.eraserMode ? qsTr("Eraser size") : qsTr("Pen size")) + ": " + value
        }
        Item {
            visible: win.drawMode
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            Rectangle {
                anchors.centerIn: parent
                readonly property real size: Math.max(4, Math.min(24, (win.eraserMode ? win.eraserWidth / 2 : win.penWidth)))
                width: size
                height: size
                radius: win.eraserMode ? 3 : size / 2
                color: win.eraserMode ? "transparent" : win.penColor
                border.color: win.eraserMode ? ui.text : "transparent"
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
