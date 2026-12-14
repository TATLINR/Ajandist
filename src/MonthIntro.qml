import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The page that opens each month, as a printed planner has one: the month's
// name in its own colour, its theme, and one line to carry through the weeks.
// Any click outside, Enter or Esc returns to the day.
Item {
    id: intro
    objectName: "monthIntro"
    visible: opacity > 0
    opacity: shown ? 1 : 0
    focus: shown

    property bool shown: false
    property int month: 0
    readonly property var info: win.months[month]
    readonly property color hue: win.darkPage ? Qt.lighter(info.color, 1.25) : Qt.darker(info.color, 1.45)

    function show(index) {
        month = index
        shown = true
        forceActiveFocus()
    }
    function hide() { shown = false }

    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    Keys.onEscapePressed: hide()
    Keys.onReturnPressed: hide()
    Keys.onEnterPressed: hide()
    Keys.onSpacePressed: hide()

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(ui.bg, 0.86)
        MouseArea { anchors.fill: parent; onClicked: intro.hide() }
    }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 720)
        height: Math.min(parent.height - 40, content.implicitHeight + 120)
        radius: 14
        border.color: win.pageBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: win.pageTop }
            GradientStop { position: 1.0; color: win.pageBottom }
        }
        transform: Translate {
            y: intro.shown ? 0 : 12
            Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        }
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Math.min(64, sheet.width / 10)
            anchors.rightMargin: Math.min(64, sheet.width / 10)
            spacing: 0

            Text {
                text: Qt.locale().monthName(intro.month, Locale.LongFormat)
                color: intro.hue
                font.family: ui.display
                font.pixelSize: Math.min(88, sheet.width / 7)
                font.weight: Font.Bold
            }
            Text {
                Layout.topMargin: 2
                text: intro.info.theme
                color: win.inkSoft
                font.family: ui.serif
                font.italic: true
                font.pixelSize: 18
            }
            Rectangle {
                Layout.topMargin: 28
                Layout.preferredWidth: 48
                Layout.preferredHeight: 2
                color: intro.hue
            }
            Text {
                Layout.fillWidth: true
                Layout.topMargin: 24
                text: intro.info.quote
                color: win.ink
                font.family: ui.serif
                font.pixelSize: 22
                lineHeight: 1.35
                wrapMode: Text.Wrap
            }
            AbstractButton {
                id: startButton
                Layout.topMargin: 36
                implicitWidth: startRow.implicitWidth + 36
                implicitHeight: 42
                hoverEnabled: true
                onClicked: intro.hide()
                background: Rectangle {
                    radius: 21
                    color: startButton.hovered ? Qt.alpha(win.ink, 0.9) : win.ink
                }
                contentItem: Item {
                    Row {
                        id: startRow
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            text: qsTr("Start the month")
                            color: win.paper
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron-right"
                            size: 15
                            stroke: 2.4
                            color: win.paper
                        }
                    }
                }
            }
        }
    }
}
