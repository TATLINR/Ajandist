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
    color: "#101014"

    Material.theme: Material.Dark
    Material.accent: theme.accent
    Material.roundedScale: theme.radius

    readonly property var pageTypes: ["agenda", "lines", "dots", "blank"]
    readonly property var styleIds: ["plain", "book", "hand", "mono"]
    readonly property var pageTypeNames: [qsTr("Agenda"), qsTr("Lines"), qsTr("Dots"), qsTr("Blank")]
    readonly property var styleNames: [qsTr("Plain"), qsTr("Book"), qsTr("Handwriting"), qsTr("Mono")]

    property bool helpVisible: false
    property bool drawMode: false
    property string penColor: theme.accent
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
                color: "#17171b"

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
                        Label {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: backend.longDate
                            font.bold: true
                            font.pixelSize: 16
                            elide: Text.ElideRight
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

                        Label { text: qsTr("Page") }
                        ComboBox {
                            model: win.pageTypeNames
                            currentIndex: win.pageTypes.indexOf(backend.pageType)
                            onActivated: backend.setPageType(win.pageTypes[index])
                        }
                        Label { text: qsTr("Style") }
                        ComboBox {
                            model: win.styleNames
                            currentIndex: win.styleIds.indexOf(backend.fontStyle)
                            onActivated: backend.setFontStyle(win.styleIds[index])
                        }
                        Label { text: qsTr("Size") }
                        SpinBox {
                            from: 11
                            to: 24
                            value: backend.fontSize
                            onValueModified: backend.setFontSize(value)
                        }
                        Item { Layout.fillWidth: true }
                        Label { text: qsTr("Pen"); visible: win.drawMode }
                        Repeater {
                            model: ["#FFD60A", "#FF6B6B", "#69DB7C", "#74C0FC"]
                            visible: win.drawMode
                            delegate: Rectangle {
                                width: 20
                                height: 20
                                radius: 10
                                color: modelData
                                border.width: win.penColor === modelData ? 2 : 0
                                border.color: "#ffffff"
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: win.penColor = modelData
                                }
                            }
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

                Loader {
                    anchors.fill: parent
                    source: backend.pageType === "agenda" ? "qrc:/AgendaPage.qml" : "qrc:/NotesPage.qml"
                }

                // Always on top, but mouse events reach the text fields until
                // drawing is switched on. Strokes stay on the page they were
                // drawn on because the backend stores them per date.
                DrawingCanvas {
                    id: canvas
                    objectName: "drawingCanvas"
                    anchors.fill: parent
                    z: 5
                    drawMode: win.drawMode
                    penColor: win.penColor
                    penWidth: win.penWidth
                }

                Connections {
                    target: backend
                    function onPageChanged() { canvas.load() }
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
                    color: "#2b2b33"
                    border.color: theme.accent
                    Label {
                        id: bannerText
                        anchors.centerIn: parent
                        width: parent.width - 20
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        color: "#f5f5f5"
                    }
                    Timer {
                        id: bannerTimer
                        interval: 5000
                        onTriggered: banner.visible = false
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                color: "#17171b"
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: backend.status
                    color: "#9a9aa4"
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
    }

    Component.onCompleted: backend.playPageSound()
}
