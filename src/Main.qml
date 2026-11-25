import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1120
    height: 780
    minimumWidth: 820
    minimumHeight: 600
    visible: true
    title: qsTr("Planner")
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
    readonly property var pageTypes: ["agenda", "lines", "dots", "blank"]
    readonly property var styleIds: ["plain", "book", "hand", "mono"]
    readonly property var pageTypeNames: [qsTr("Agenda"), qsTr("Lines"), qsTr("Dots"), qsTr("Blank")]
    readonly property var styleNames: [qsTr("Plain"), qsTr("Book"), qsTr("Handwriting"), qsTr("Mono")]

    property bool helpVisible: false
    property bool drawMode: false
    property QtObject calendar: datePicker
    property string penColor: "#8a6a4a"
    property int penWidth: 3

    // The chosen writing style follows every page, including new ones.
    property string textFont: backend.fontStyle === "book" ? "Noto Serif, Liberation Serif"
                            : backend.fontStyle === "hand" ? "Caveat, Noto Serif, Liberation Serif"
                            : backend.fontStyle === "mono" ? "JetBrains Mono, Liberation Mono"
                            : "Noto Sans, Liberation Sans"
    property bool textItalic: backend.fontStyle === "hand"
    property int textSize: backend.fontSize

    // F1 and Ctrl-based keys keep the space bar and plain letters available
    // for writing, which is the whole point of a planner.
    Shortcut { sequence: "F1"; context: Qt.ApplicationShortcut; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Ctrl+Q"; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+D"; context: Qt.ApplicationShortcut; onActivated: win.drawMode = !win.drawMode }
    Shortcut { sequence: "Ctrl+E"; context: Qt.ApplicationShortcut; enabled: win.drawMode; onActivated: win.eraserMode = !win.eraserMode }
    Shortcut { sequence: "Ctrl+Left"; context: Qt.ApplicationShortcut; onActivated: backend.stepDay(-1) }
    Shortcut { sequence: "Ctrl+Right"; context: Qt.ApplicationShortcut; onActivated: backend.stepDay(1) }
    Shortcut { sequence: "Ctrl+T"; context: Qt.ApplicationShortcut; onActivated: backend.goToday() }
    Shortcut { sequence: "Ctrl+N"; context: Qt.ApplicationShortcut; onActivated: reminderDrawer.open() }
    Shortcut { sequence: "Ctrl+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode; onActivated: canvas.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode; onActivated: canvas.redo() }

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
                Layout.preferredHeight: 96
                color: win.chrome

                Column {
                    anchors.fill: parent

                    RowLayout {
                        width: parent.width
                        height: 48
                        spacing: 4
                        anchors.margins: 6

                        ToolButton {
                            text: "◀"
                            onClicked: backend.stepDay(-1)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Previous day")
                        }
                        ToolButton {
                            text: qsTr("Today")
                            onClicked: backend.goToday()
                        }
                        ToolButton {
                            text: "▶"
                            onClicked: backend.stepDay(1)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Next day")
                        }
                        ToolButton {
                            text: "▦"
                            onClicked: datePicker.openFor(backend.date)
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Pick a date")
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
                                text: backend.longDate
                                color: "#f2eadb"
                                font.family: "Noto Serif, Liberation Serif"
                                font.bold: true
                                font.pixelSize: 17
                                elide: Text.ElideRight
                            }
                        }

                        ToolButton {
                            text: "♪"
                            checkable: true
                            checked: backend.soundEnabled
                            onClicked: {
                                backend.setSoundEnabled(checked)
                                if (checked)
                                    backend.playPageSound()
                            }
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Sound")
                        }
                        ToolButton {
                            text: "✎"
                            checkable: true
                            checked: win.drawMode
                            onClicked: win.drawMode = checked
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Draw")
                        }
                        ToolButton {
                            text: win.darkPage ? "☀" : "☾"
                            checkable: true
                            checked: win.darkPage
                            onClicked: win.darkPage = checked
                            ToolTip.visible: hovered
                            ToolTip.text: win.darkPage ? qsTr("Cream page") : qsTr("Dark page")
                        }
                        ToolButton {
                            text: "♟"
                            onClicked: reminderDrawer.open()
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Reminders")
                        }
                        ToolButton {
                            text: "?"
                            onClicked: win.helpVisible = true
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Help")
                        }
                    }

                    RowLayout {
                        width: parent.width
                        height: 48
                        spacing: 10
                        anchors.margins: 6

                        Label { text: qsTr("Page"); color: "#e6ddcc" }
                        ComboBox {
                            model: win.pageTypeNames
                            currentIndex: win.pageTypes.indexOf(backend.pageType)
                            onActivated: backend.setPageType(win.pageTypes[index])
                        }
                        Label { text: qsTr("Style"); color: "#e6ddcc" }
                        ComboBox {
                            model: win.styleNames
                            currentIndex: win.styleIds.indexOf(backend.fontStyle)
                            onActivated: backend.setFontStyle(win.styleIds[index])
                        }
                        Label { text: qsTr("Size"); color: "#e6ddcc" }
                        SpinBox {
                            from: 11
                            to: 24
                            value: backend.fontSize
                            onValueModified: backend.setFontSize(value)
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: win.eraserMode ? qsTr("Eraser") : qsTr("Pen")
                            visible: win.drawMode
                            color: "#e6ddcc"
                        }
                        Repeater {
                            model: ["#8a6a4a", "#a44a3f", "#4f6b52", "#42637a"]
                            visible: win.drawMode && !win.eraserMode
                            delegate: Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                color: modelData
                                border.width: win.penColor === modelData ? 2 : 0
                                border.color: "#f2eadb"
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        win.penColor = modelData
                                        win.eraserMode = false
                                    }
                                }
                            }
                        }
                        ToolButton {
                            text: "▱"
                            checkable: true
                            checked: win.eraserMode
                            visible: win.drawMode
                            onClicked: win.eraserMode = checked
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Eraser")
                        }
                        ToolButton { text: "↶"; visible: win.drawMode; onClicked: canvas.undo(); ToolTip.visible: hovered; ToolTip.text: qsTr("Undo") }
                        ToolButton { text: "↷"; visible: win.drawMode; onClicked: canvas.redo(); ToolTip.visible: hovered; ToolTip.text: qsTr("Redo") }
                        ToolButton { text: "⌫"; visible: win.drawMode; onClicked: canvas.clear(); ToolTip.visible: hovered; ToolTip.text: qsTr("Clear") }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    id: paperShadow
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
                    anchors.margins: 12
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

                    // A shaded spine gives the page a bound, book-like edge.
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 18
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
                    }

                    Item {
                        id: pageSurface
                        anchors.fill: parent
                        anchors.leftMargin: 30
                        anchors.rightMargin: 16
                        anchors.topMargin: 14
                        anchors.bottomMargin: 16
                        transform: Translate { id: flipShift; x: 0 }

                        Loader {
                            anchors.fill: parent
                            source: backend.pageType === "agenda" ? "qrc:/AgendaPage.qml" : "qrc:/NotesPage.qml"
                        }

                        // Always on top, but mouse events reach the text fields
                        // until drawing is switched on. Drawings belong to the
                        // page they were made on and reload with it.
                        DrawingCanvas {
                            id: canvas
                            objectName: "drawingCanvas"
                            anchors.fill: parent
                            z: 5
                            drawMode: win.drawMode
                            eraser: win.eraserMode
                            penColor: win.penColor
                            penWidth: win.penWidth
                        }
                    }

                    // Clicking the page edges turns the page, like a book.
                    MouseArea {
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 28
                        z: 7
                        enabled: !win.drawMode
                        hoverEnabled: true
                        onClicked: backend.stepDay(-1)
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
                        enabled: !win.drawMode
                        hoverEnabled: true
                        onClicked: backend.stepDay(1)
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
                        function onPageChanged() { canvas.load() }
                        function onDateChanged() { flip.start() }
                        function onReminderTriggered(title) {
                            bannerText.text = title
                            banner.visible = true
                            bannerTimer.restart()
                        }
                    }

                    Rectangle {
                        id: banner
                        visible: false
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        z: 10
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
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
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
    }

    Component.onCompleted: backend.playPageSound()
}
