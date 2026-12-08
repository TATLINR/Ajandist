import QtQuick
import QtQuick.Controls

// A quiet square button with a line icon, a hover wash and an optional
// "checked" state that takes the accent colour. Text-only buttons set `label`.
AbstractButton {
    id: button

    property string iconName: ""
    property string label: ""
    property string tip: ""
    property real iconSize: 18
    property color tint: ui.text
    property bool danger: false
    property int badge: 0

    implicitWidth: label === "" ? 34 : row.implicitWidth + 22
    implicitHeight: 34
    focusPolicy: Qt.NoFocus
    hoverEnabled: true

    ToolTip.visible: hovered && tip !== ""
    ToolTip.delay: 500
    ToolTip.text: tip

    background: Rectangle {
        radius: ui.radiusSm
        color: button.checked ? Qt.alpha(theme.accent, 0.18)
             : button.down ? ui.pressed
             : button.hovered ? ui.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.iconName !== ""
                name: button.iconName
                size: button.iconSize
                color: !button.enabled ? ui.textFaint
                     : button.checked ? theme.accent
                     : button.danger && button.hovered ? ui.danger
                     : button.tint
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.label !== ""
                text: button.label
                color: button.enabled ? (button.checked ? theme.accent : button.tint) : ui.textFaint
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
        Rectangle {
            visible: button.badge > 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 3
            anchors.topMargin: 3
            width: Math.max(17, badgeText.implicitWidth + 9)
            height: 17
            radius: 8.5
            color: ui.raised
            border.color: ui.bg
            border.width: 2
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: button.badge
                color: ui.text
                font.pixelSize: 9
                font.bold: true
            }
        }
    }
}
