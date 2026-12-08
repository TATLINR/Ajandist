import QtQuick
import QtQuick.Controls

// A button of the dark floating toolbar over a selected page object.
AbstractButton {
    id: button
    property string iconName: ""
    property string tip: ""
    property bool danger: false
    width: 30
    height: 30
    hoverEnabled: true
    focusPolicy: Qt.NoFocus
    ToolTip.visible: hovered && tip !== ""
    ToolTip.delay: 300
    ToolTip.text: tip
    background: Rectangle {
        radius: 7
        color: button.checked ? Qt.alpha(theme.accent, 0.35)
             : button.hovered ? (button.danger ? ui.danger : Qt.rgba(1, 1, 1, 0.12))
             : "transparent"
    }
    contentItem: Icon {
        name: button.iconName
        size: 15
        color: "#ffffff"
    }
}
