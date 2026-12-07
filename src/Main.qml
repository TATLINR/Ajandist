import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1120
    height: 780
    minimumWidth: 560
    minimumHeight: 460
    visible: true
    title: "Ajandist"
    color: win.chrome

    Material.theme: Material.Dark
    Material.accent: theme.accent
    Material.roundedScale: theme.radius

    // Cream paper by default; the moon button switches this same page to a
    // true dark sheet. The Omarchy accent still drives the controls.
    property bool darkPage: false
    property bool eraserMode: false
    readonly property color paper: darkPage ? "#0b0b0c" : "#efe8da"
    readonly property color ink: darkPage ? "#ece6da" : "#3a332a"
    readonly property color inkSoft: darkPage ? "#9c9486" : "#847968"
    readonly property color rule: darkPage ? "#36342f" : "#d2c6b1"
    readonly property color chrome: darkPage ? "#000000" : "#242017"
    readonly property color pageTop: darkPage ? "#171717" : "#f5eddf"
    readonly property color pageMid: darkPage ? "#0d0d0e" : "#efe6d5"
    readonly property color pageBottom: darkPage ? "#000000" : "#e6dbc6"
    readonly property color pageBorder: darkPage ? "#303030" : "#c6b99f"
    readonly property color spineTop: darkPage ? "#252525" : "#cbbeaa"
    readonly property color spineMid: darkPage ? "#2f2f2f" : "#d8ccb7"
    readonly property color spineBottom: darkPage ? "#1c1c1c" : "#c3b69f"
    readonly property color spineLine: darkPage ? "#3a3a3a" : "#b9aa91"
    readonly property string grainColor: darkPage ? "rgba(255,255,255,0.030)" : "rgba(120,100,70,0.035)"
    readonly property var pageTypes: ["agenda", "lines", "grid", "dots", "blank"]
    // The top bar carries the shape picker next to the pen in the open book,
    // where the toolbar's own page selector is hidden.
    readonly property var shapeTypes: ["lines", "grid", "dots", "blank"]
    readonly property var shapeNames: [qsTr("Lines"), qsTr("Grid"),
                                       qsTr("Dots"), qsTr("Blank")]
    readonly property int shapeIndex: {
        const i = shapeTypes.indexOf(backend.pageType)
        return i >= 0 ? i : shapeTypes.indexOf("blank")
    }
    readonly property var styleIds: ["plain", "book", "hand", "cursive", "print", "news", "typewriter", "mono"]
    readonly property var pageTypeNames: [qsTr("Agenda"), qsTr("Lines"), qsTr("Grid"),
                                          qsTr("Dots"), qsTr("Blank")]
    readonly property var styleNames: [qsTr("Plain"), qsTr("Book"), qsTr("Handwriting"),
                                       qsTr("Cursive"), qsTr("Print"), qsTr("Newspaper"),
                                       qsTr("Typewriter"), qsTr("Mono")]

    property bool helpVisible: false
    property bool drawMode: false
    property QtObject calendar: datePicker
    property string penColor: "#8a6a4a"
    property int penWidth: 3
    property int eraserWidth: 16
    property bool penPaletteOpen: false
    // The note TextArea currently owning the selection; used to colour only
    // the selected text instead of the whole page.
    property var activeNoteEdit: null
    property var colorSelTarget: null
    property int colorSelStart: -1
    property int colorSelEnd: -1
    property string colorSelText: ""

    // Remembers the selection even if pressing the toolbar button collapses
    // it. getText() later proves the stored range still holds those letters.
    function rememberNoteSelection(edit, start, end, text) {
        colorSelTarget = edit
        colorSelStart = Math.min(start, end)
        colorSelEnd = Math.max(start, end)
        colorSelText = text
    }

    function clearNoteSelection() {
        colorSelTarget = null
        colorSelStart = -1
        colorSelEnd = -1
        colorSelText = ""
    }

    function captureNoteSelection() {
        const edit = activeNoteEdit
        if (edit && edit.selectedText.length > 0) {
            rememberNoteSelection(edit, edit.selectionStart, edit.selectionEnd,
                                  edit.selectedText)
            return true
        }
        if (colorSelTarget && colorSelEnd > colorSelStart
            && colorSelTarget.getText(colorSelStart, colorSelEnd) === colorSelText)
            return true
        clearNoteSelection()
        return false
    }

    // Colours just the captured selection; with no selection it changes the
    // page's default ink colour, as before.
    function applyNoteColor(color) {
        if (!captureNoteSelection()) {
            backend.setTextColor(color)
            return false
        }
        backend.setSelectionColor(colorSelTarget.textDocument,
                                  colorSelStart, colorSelEnd, color)
        if (colorSelTarget.slotIndex !== undefined)
            backend.storeSlotText(colorSelTarget.slotIndex,
                                  colorSelTarget.textDocument)
        else
            backend.storePageText(colorSelTarget.textDocument)
        return true
    }

    // A wide window opens the book: schedule on the left, notes on the right.
    // A narrow window keeps the familiar single sheet and its page selector.
    readonly property bool spread: width >= 1400
    readonly property bool compact: width < 900
    property QtObject activeCanvas: backend.coverMode ? coverSheet.canvas
                                                      : spread ? rightSheet.canvas
                                                               : singleSheet.canvas

    // The chosen writing style follows every page, including new ones. Each
    // style uses a bundled font so it looks the same on every machine. Qt falls
    // back for missing glyphs, so a single family name is enough here.
    property string textFont: backend.fontStyle === "book" ? "Noto Serif"
                            : backend.fontStyle === "hand" ? "Caveat"
                            : backend.fontStyle === "cursive" ? "Dancing Script"
                            : backend.fontStyle === "print" ? "Patrick Hand"
                            : backend.fontStyle === "news" ? "Playfair Display"
                            : backend.fontStyle === "typewriter" ? "Courier Prime"
                            : backend.fontStyle === "mono" ? "JetBrains Mono"
                            : "Noto Sans"
    property bool textItalic: false
    property int textSize: backend.fontSize
    property color textColor: backend.textColor === "" ? win.ink : backend.textColor

    // Drawing controls are shared by the roomy toolbar and the compact one,
    // so split-screen users get the same tools on their own row.
    Component {
        id: drawTools
        RowLayout {
            spacing: win.compact ? 4 : 6
            Label {
                text: win.eraserMode ? qsTr("Eraser") : qsTr("Pen")
                visible: win.drawMode
                color: "#e6ddcc"
                font.pixelSize: 12
            }
            // No colour dot is left on screen: the pen popup opens from the ✎
            // button in the top row and closes as soon as a colour is picked.
            Rectangle {
                objectName: "penSizeDot"
                visible: win.drawMode
                width: Math.min(10, 4 + win.penWidth / 3)
                height: width
                radius: width / 2
                color: "#e6ddcc"
                opacity: 0.85
                ToolTip.visible: penSizeDotMouse.containsMouse
                ToolTip.text: qsTr("Pen size")
                MouseArea {
                    id: penSizeDotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                }
            }
            SmallToolButton {
                text: "▱"
                checkable: true
                checked: win.eraserMode
                visible: win.drawMode
                onClicked: {
                    win.eraserMode = checked
                    if (checked)
                        win.penPaletteOpen = false
                }
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Eraser")
            }
            SizeStepper {
                objectName: "penSizeBox"
                visible: win.drawMode
                from: 1
                to: 24
                value: win.penWidth
                onModified: function(value) { win.penWidth = value }
            }
            Label {
                visible: win.drawMode
                text: "•—•"
                color: "#a99e8b"
                font.pixelSize: 10
                ToolTip.visible: sizeScaleMouse.containsMouse
                ToolTip.text: qsTr("Small / large")
                MouseArea {
                    id: sizeScaleMouse
                    anchors.fill: parent
                    hoverEnabled: true
                }
            }
            SizeStepper {
                objectName: "eraserSizeBox"
                visible: win.drawMode
                from: 6
                to: 48
                stepSize: 2
                value: win.eraserWidth
                onModified: function(value) { win.eraserWidth = value }
            }
            Rectangle {
                objectName: "eraserSizeDot"
                visible: win.drawMode
                width: Math.min(12, 6 + win.eraserWidth / 6)
                height: width
                radius: 2
                color: "transparent"
                border.color: "#e6ddcc"
                border.width: 1
                ToolTip.visible: eraserSizeDotMouse.containsMouse
                ToolTip.text: qsTr("Eraser size")
                MouseArea {
                    id: eraserSizeDotMouse
                    anchors.fill: parent
                    hoverEnabled: true
                }
            }
            SmallToolButton { text: "↶"; visible: win.drawMode; onClicked: activeCanvas.undo(); ToolTip.visible: hovered; ToolTip.text: qsTr("Undo") }
            SmallToolButton { text: "↷"; visible: win.drawMode; onClicked: activeCanvas.redo(); ToolTip.visible: hovered; ToolTip.text: qsTr("Redo") }
            SmallToolButton { text: "⌫"; visible: win.drawMode; onClicked: activeCanvas.clear(); ToolTip.visible: hovered; ToolTip.text: qsTr("Clear") }
        }
    }

    // F1 and Ctrl-based keys keep the space bar and plain letters available
    // for writing, which is the whole point of a planner.
    Shortcut { sequence: "F1"; context: Qt.ApplicationShortcut; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Ctrl+Q"; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+D"; context: Qt.ApplicationShortcut; enabled: !backend.coverMode; onActivated: win.drawMode = !win.drawMode }
    Shortcut { sequence: "Ctrl+E"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: win.eraserMode = !win.eraserMode }
    Shortcut { sequence: "Ctrl+Left"; context: Qt.ApplicationShortcut; onActivated: backend.stepDay(-1) }
    Shortcut { sequence: "Ctrl+Right"; context: Qt.ApplicationShortcut; onActivated: backend.stepDay(1) }
    Shortcut { sequence: "Ctrl+T"; context: Qt.ApplicationShortcut; onActivated: backend.goToday() }
    Shortcut { sequence: "Ctrl+Home"; context: Qt.ApplicationShortcut; onActivated: backend.showCover() }
    Shortcut { sequence: "Ctrl+N"; context: Qt.ApplicationShortcut; onActivated: reminderDrawer.open() }
    Shortcut { sequence: "Ctrl+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: activeCanvas.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: activeCanvas.redo() }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: win.compact ? 126 : 88
                color: win.chrome

                Column {
                    anchors.fill: parent

                    RowLayout {
                        width: parent.width
                        height: 40
                        spacing: win.compact ? 2 : 4
                        anchors.margins: 6

                        SmallToolButton {
                            text: "◀"
                            onClicked: backend.stepDay(-1)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Previous day")
                        }
                        SmallToolButton {
                            text: qsTr("Today")
                            onClicked: backend.goToday()
                        }
                        SmallToolButton {
                            text: "▶"
                            onClicked: backend.stepDay(1)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Next day")
                        }
                        SmallToolButton {
                            text: "▦"
                            onClicked: datePicker.openFor(backend.date)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Pick a date")
                        }
                        SmallToolButton {
                            text: "⌂"
                            visible: !backend.coverMode
                            onClicked: backend.showCover()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Cover page")
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: datePicker.openFor(backend.date)
                            }
                            Label {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: backend.coverMode ? qsTr("Cover") + " · " + backend.coverYear
                                                        : backend.longDate
                                color: "#f2eadb"
                                font.family: "Noto Serif, Liberation Serif"
                                font.bold: true
                                font.pixelSize: win.compact ? 13 : 15
                                elide: Text.ElideRight
                            }
                        }

                        SmallToolButton {
                            id: penToolButton
                            objectName: "penToolButton"
                            text: "✎"
                            visible: !backend.coverMode
                            checkable: true
                            checked: win.drawMode
                            onClicked: {
                                win.drawMode = checked
                                win.penPaletteOpen = checked
                                if (checked)
                                    penColorPalette.open()
                                else
                                    penColorPalette.close()
                            }
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Draw")
                        }
                        // Page shape right beside the pen: in the open book the
                        // second-row page selector is hidden, so the notes page
                        // keeps its pattern control up here instead.
                        SmallComboBox {
                            id: noteShapeBox
                            objectName: "noteShapeBox"
                            visible: win.spread && !backend.coverMode
                            Layout.preferredWidth: 104
                            Layout.alignment: Qt.AlignVCenter
                            model: win.shapeNames
                            currentIndex: 0
                            Material.foreground: "#f2eadb"
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Page shape")
                            Binding {
                                target: noteShapeBox
                                property: "currentIndex"
                                value: win.shapeIndex
                                restoreMode: Binding.RestoreNone
                            }
                            onActivated: function(index) {
                                backend.setPageType(win.shapeTypes[index])
                            }
                        }
                        SmallToolButton {
                            id: settingsButton
                            objectName: "settingsButton"
                            text: "⚙"
                            onClicked: settingsMenu.opened ? settingsMenu.close() : settingsMenu.open()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Settings")
                        }
                        SmallToolButton {
                            text: "♟"
                            onClicked: reminderDrawer.open()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Reminders")
                        }
                    }

                    RowLayout {
                        width: parent.width
                        height: win.compact ? 42 : 44
                        visible: !backend.coverMode
                        spacing: win.compact ? 4 : 7
                        anchors.margins: 6

                        // Flat, compact controls: the dropdowns and the size
                        // stepper sit in one row, centred, with no headings.
                        SmallComboBox {
                            model: win.pageTypeNames
                            visible: !win.spread
                            Layout.preferredWidth: win.compact ? 88 : 118
                            Layout.alignment: Qt.AlignVCenter
                            currentIndex: win.pageTypes.indexOf(backend.pageType)
                            onActivated: function(index) { backend.setPageType(win.pageTypes[index]) }
                        }
                        SmallComboBox {
                            model: win.styleNames
                            Layout.preferredWidth: win.compact ? 110 : 118
                            Layout.alignment: Qt.AlignVCenter
                            currentIndex: win.styleIds.indexOf(backend.fontStyle)
                            onActivated: function(index) { backend.setFontStyle(win.styleIds[index]) }
                        }
                        SmallToolButton {
                            id: textColorButton
                            objectName: "textColorButton"
                            text: qsTr("Colors")
                            Layout.alignment: Qt.AlignVCenter
                            onClicked: {
                                // Capture selection now, before focus moves to the popup.
                                win.captureNoteSelection()
                                textColorPalette.open()
                            }
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Text colour")
                        }
                        SizeStepper {
                            objectName: "fontSizeBox"
                            Layout.alignment: Qt.AlignVCenter
                            from: 11
                            to: 24
                            value: backend.fontSize
                            onModified: function(value) { backend.setFontSize(value) }
                        }
                        // The spacer keeps the drawing tools together on the
                        // right instead of letting them spread over the row.
                        Item { Layout.fillWidth: true }
                        Loader {
                            Layout.preferredWidth: item ? item.implicitWidth : 0
                            Layout.preferredHeight: 40
                            sourceComponent: win.compact ? null : drawTools
                        }
                    }

                    // A split screen gets its own row for the drawing tools.
                    RowLayout {
                        width: parent.width
                        height: 40
                        visible: win.compact && !backend.coverMode
                        spacing: 4
                        anchors.margins: 6
                        Item { Layout.fillWidth: true }
                        Loader {
                            Layout.preferredWidth: item ? item.implicitWidth : 0
                            Layout.preferredHeight: 40
                            sourceComponent: win.compact ? drawTools : null
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Row {
                    anchors.fill: parent
                    spacing: 0

                    Item {
                        width: win.spread ? (parent.width - 14) / 2 : parent.width
                        height: parent.height

                        PaperSheet {
                            id: singleSheet
                            objectName: "singleSheet"
                            anchors.fill: parent
                            visible: !win.spread && !backend.coverMode
                            side: "single"
                            drawHere: true
                            pageSource: backend.pageType === "agenda" ? "qrc:/AgendaPage.qml" : "qrc:/NotesPage.qml"
                            onTurn: function(delta) { backend.stepDay(delta) }
                        }

                        PaperSheet {
                            id: leftSheet
                            objectName: "leftSheet"
                            anchors.fill: parent
                            visible: win.spread && !backend.coverMode
                            side: "left"
                            pageSource: "qrc:/AgendaPage.qml"
                            onTurn: function(delta) { backend.stepDay(delta) }
                        }
                    }

                    // The shadowed gutter between the two halves of the book.
                    Rectangle {
                        width: 14
                        height: parent.height
                        visible: win.spread && !backend.coverMode
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: win.spineBottom }
                            GradientStop { position: 0.5; color: win.spineTop }
                            GradientStop { position: 1.0; color: win.spineBottom }
                        }
                    }

                    Item {
                        width: win.spread ? (parent.width - 14) / 2 : 0
                        height: parent.height
                        visible: win.spread && !backend.coverMode

                        PaperSheet {
                            id: rightSheet
                            objectName: "rightSheet"
                            anchors.fill: parent
                            side: "right"
                            drawHere: true
                            pageSource: "qrc:/NotesPage.qml"
                            onTurn: function(delta) { backend.stepDay(delta) }
                        }
                    }
                }

                // The opening sheet sits above the book until the user turns
                // forward. It is a single sheet even in the wide spread so the
                // year and the identity card get room to breathe.
                PaperSheet {
                    id: coverSheet
                    objectName: "coverSheet"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(940, parent.width - (win.compact ? 24 : 80))
                    height: parent.height
                    visible: backend.coverMode
                    side: "single"
                    drawHere: false
                    pageSource: "qrc:/CoverPage.qml"
                    onTurn: function(delta) {
                        if (delta > 0)
                            backend.openNotebook()
                    }
                }

                Rectangle {
                    id: banner
                    visible: false
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 16
                    z: 20
                    width: Math.min(420, parent.width - 32)
                    height: 48
                    radius: Math.min(6, theme.radius)
                    color: win.chrome
                    border.color: theme.accent
                    Label {
                        id: bannerText
                        anchors.centerIn: parent
                        width: parent.width - 20
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: "#f5eee0"
                    }
                    Timer {
                        id: bannerTimer
                        interval: 5000
                        onTriggered: banner.visible = false
                    }
                }

                Connections {
                    target: backend
                    function onReminderTriggered(title) {
                        bannerText.text = title
                        banner.visible = true
                        bannerTimer.restart()
                    }
                    function onCoverModeChanged() {
                        if (backend.coverMode) {
                            win.drawMode = false
                            win.eraserMode = false
                            win.penPaletteOpen = false
                            win.clearNoteSelection()
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: win.compact ? 26 : 30
                color: win.chrome
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: backend.status
                    color: "#a99e8b"
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }
        }

        ReminderDrawer {
            id: reminderDrawer
            z: 30
        }

        HelpOverlay {
            z: 40
        }

        DatePicker {
            id: datePicker
            objectName: "datePicker"
            z: 50
        }

        // Sound, dark page and help share one small menu so the top bar stays
        // short; the menu's heading names the group.
        Popup {
            id: settingsMenu
            objectName: "settingsMenu"
            width: 188
            padding: 8
            modal: false
            focus: true
            closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
            onOpened: {
                const p = settingsButton.mapToItem(win.contentItem,
                                                   settingsButton.width,
                                                   settingsButton.height)
                x = Math.max(8, Math.min(p.x - width, win.width - width - 8))
                y = p.y + 4
            }
            background: Rectangle {
                color: win.chrome
                border.color: theme.accent
                radius: Math.min(6, theme.radius)
            }
            contentItem: ColumnLayout {
                spacing: 2

                Label {
                    Layout.leftMargin: 8
                    Layout.topMargin: 2
                    Layout.bottomMargin: 4
                    text: qsTr("Settings")
                    color: "#f2eadb"
                    font.bold: true
                    font.pixelSize: 13
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: win.rule
                    opacity: 0.45
                }

                Item {
                    objectName: "settingsSound"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: soundMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8
                        Label { text: "♪"; color: "#f2eadb"; font.pixelSize: 14 }
                        Label {
                            text: qsTr("Sound")
                            color: "#f2eadb"
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        Label {
                            text: backend.soundEnabled ? "✓" : ""
                            color: theme.accent
                            font.pixelSize: 13
                        }
                    }
                    MouseArea {
                        id: soundMouse
                        objectName: "settingsSoundMouse"
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            const on = !backend.soundEnabled
                            backend.setSoundEnabled(on)
                            if (on)
                                backend.playPageSound()
                        }
                    }
                }

                Item {
                    objectName: "settingsDark"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: darkMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8
                        Label {
                            text: win.darkPage ? "☀" : "☾"
                            color: "#f2eadb"
                            font.pixelSize: 14
                        }
                        Label {
                            text: qsTr("Dark page")
                            color: "#f2eadb"
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                        Label {
                            text: win.darkPage ? "✓" : ""
                            color: theme.accent
                            font.pixelSize: 13
                        }
                    }
                    MouseArea {
                        id: darkMouse
                        objectName: "settingsDarkMouse"
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: win.darkPage = !win.darkPage
                    }
                }

                Item {
                    objectName: "settingsHelp"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: helpMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8
                        Label { text: "?"; color: "#f2eadb"; font.pixelSize: 14 }
                        Label {
                            text: qsTr("Help")
                            color: "#f2eadb"
                            font.pixelSize: 12
                            Layout.fillWidth: true
                        }
                    }
                    MouseArea {
                        id: helpMouse
                        objectName: "settingsHelpMouse"
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            settingsMenu.close()
                            win.helpVisible = true
                        }
                    }
                }
            }
        }

        // Pen colours appear only while the ✎ button is pressed. Nothing
        // coloured stays on the toolbar once a colour has been picked.
        Popup {
            id: penColorPalette
            objectName: "penColorPalette"
            width: 104
            height: 34
            padding: 6
            modal: false
            focus: false
            onOpened: {
                const p = penToolButton.mapToItem(win.contentItem, 0, penToolButton.height)
                x = Math.min(p.x, win.width - width - 8)
                y = p.y + 4
            }
            onClosed: win.penPaletteOpen = false
            background: Rectangle {
                color: win.chrome
                border.color: theme.accent
                radius: Math.min(6, theme.radius)
            }
            contentItem: Row {
                spacing: 5
                Repeater {
                    model: ["#8a6a4a", "#a44a3f", "#4f6b52", "#42637a"]
                    delegate: Rectangle {
                        objectName: "penColorSwatch"
                        width: 16
                        height: 16
                        radius: 8
                        color: modelData
                        border.width: win.penColor === modelData ? 2 : 0
                        border.color: theme.accent
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                win.penColor = modelData
                                win.eraserMode = false
                                penColorPalette.close()
                            }
                        }
                    }
                }
            }
        }

        // Opens right under the writing heading, as a small "Renkler" palette.
        Popup {
            id: textColorPalette
            objectName: "textColorPalette"
            width: 148
            height: 38
            padding: 6
            modal: false
            focus: false
            onOpened: {
                const p = textColorButton.mapToItem(win.contentItem, 0, textColorButton.height)
                x = p.x
                y = p.y + 4
            }
            background: Rectangle {
                color: win.chrome
                border.color: theme.accent
                radius: Math.min(6, theme.radius)
            }
            contentItem: Row {
                spacing: 4
                Repeater {
                    model: ["", "#3a332a", "#8a6a4a", "#a44a3f", "#4f6b52", "#42637a"]
                    delegate: Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        color: modelData === "" ? win.ink : modelData
                        border.width: backend.textColor === modelData ? 2 : 0
                        border.color: theme.accent
                        ToolTip.visible: colorMouse.containsMouse
                        ToolTip.text: modelData === "" ? qsTr("Auto") : modelData
                        MouseArea {
                            id: colorMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                win.applyNoteColor(modelData)
                                textColorPalette.close()
                            }
                        }
                    }
                }
            }
        }
    }

    onDrawModeChanged: {
        if (!drawMode) {
            penPaletteOpen = false
            penColorPalette.close()
        }
    }

    Component.onCompleted: {
        // A split-screen window may start in half a monitor; never open larger
        // than the screen it is placed on.
        if (width > Screen.width - 32)
            width = Screen.width - 32
        if (height > Screen.height - 32)
            height = Screen.height - 32
        backend.playPageSound()
    }
}
