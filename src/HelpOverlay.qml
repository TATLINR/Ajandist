import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: help
    anchors.fill: parent
    visible: opacity > 0
    opacity: win.helpVisible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 160 } }

    readonly property var keys: [
        ["Ctrl+F", qsTr("Search the planner")],
        ["← / →", qsTr("Previous / next day (Esc leaves the text first)")],
        ["Ctrl+← / Ctrl+→", qsTr("Previous / next day, even while typing")],
        ["Ctrl+T", qsTr("Today")],
        ["Ctrl+G", qsTr("Pick a date")],
        ["Ctrl+Home", qsTr("Cover page")],
        ["Ctrl+B", qsTr("Sidebar")],
        ["Ctrl+N", qsTr("New reminder")],
        ["Ctrl+L", qsTr("Bullet list")],
        ["Ctrl+D", qsTr("Draw")],
        ["Ctrl+H", qsTr("Highlighter")],
        ["Ctrl+E", qsTr("Eraser")],
        ["Ctrl+Z / Ctrl+Shift+Z", qsTr("Undo / redo a stroke")],
        ["Delete", qsTr("Remove the selected card, sticker or picture")],
        ["Esc", qsTr("Let go of the selection, leave drawing or sticker mode")],
        ["F1", qsTr("Help")],
        ["Ctrl+Q", qsTr("Quit")]
    ]

    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        MouseArea { anchors.fill: parent; onClicked: win.helpVisible = false }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 40)
        height: Math.min(parent.height - 40, content.implicitHeight + 48)
        radius: ui.radiusLg
        color: ui.overlay
        border.color: ui.borderStrong
        scale: win.helpVisible ? 1 : 0.97
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: content
            anchors.fill: parent
            anchors.margins: 24
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 10
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Shortcuts")
                    color: ui.text
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
                IconButton { iconName: "x"; onClicked: win.helpVisible = false }
            }

            Repeater {
                model: help.keys
                delegate: RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    Text {
                        Layout.fillWidth: true
                        text: modelData[1]
                        color: ui.text
                        font.pixelSize: 13
                    }
                    Rectangle {
                        implicitWidth: keyText.implicitWidth + 16
                        implicitHeight: 24
                        radius: 6
                        color: ui.raised
                        border.color: ui.borderStrong
                        Text {
                            id: keyText
                            anchors.centerIn: parent
                            text: modelData[0]
                            color: ui.textMuted
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 11
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.topMargin: 12
                text: qsTr("Everything saves automatically on this page.")
                color: ui.textFaint
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }
        }
    }
}
