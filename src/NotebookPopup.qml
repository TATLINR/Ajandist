import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Switch between planners, rename one, or start a new one.
Popup {
    id: popup
    objectName: "notebookPopup"
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
    padding: 6
    focus: true

    property string editing: ""
    property bool adding: false

    onClosed: {
        editing = ""
        adding = false
    }

    background: Rectangle {
        radius: ui.radius
        color: ui.overlay
        border.color: ui.borderStrong
    }

    contentItem: ColumnLayout {
        spacing: 2

        Text {
            Layout.leftMargin: 10
            Layout.topMargin: 6
            Layout.bottomMargin: 4
            text: qsTr("Planners")
            color: ui.textMuted
            font.pixelSize: 11
            font.weight: Font.DemiBold
            font.letterSpacing: 0.2
        }

        Repeater {
            model: backend.notebooks
            delegate: Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                readonly property bool active: modelData.id === backend.notebookId
                readonly property bool renaming: popup.editing === modelData.id
                HoverHandler { id: rowHover }

                Rectangle {
                    anchors.fill: parent
                    radius: ui.radiusSm
                    color: parent.active ? Qt.alpha(theme.accent, 0.14) : rowHover.hovered ? ui.hover : "transparent"
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !parent.renaming
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        backend.switchNotebook(modelData.id)
                        popup.close()
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 4
                    spacing: 8
                    Icon {
                        name: "notebook"
                        size: 16
                        color: parent.parent.active ? theme.accent : ui.textMuted
                    }
                    Text {
                        visible: !parent.parent.renaming
                        Layout.fillWidth: true
                        text: modelData.name
                        color: ui.text
                        font.pixelSize: 13
                        font.weight: parent.parent.active ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    TextField {
                        id: renameField
                        visible: parent.parent.renaming
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        text: modelData.name
                        font.pixelSize: 13
                        maximumLength: 40
                        topPadding: 0
                        bottomPadding: 0
                        onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                        onAccepted: {
                            backend.renameNotebook(modelData.id, text)
                            popup.editing = ""
                        }
                        Keys.onEscapePressed: popup.editing = ""
                    }
                    IconButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        iconName: parent.parent.renaming ? "check" : "edit"
                        iconSize: 13
                        tint: ui.textMuted
                        opacity: rowHover.hovered || parent.parent.renaming ? 1 : 0
                        tip: qsTr("Rename")
                        onClicked: {
                            if (parent.parent.renaming) {
                                backend.renameNotebook(modelData.id, renameField.text)
                                popup.editing = ""
                            } else {
                                popup.editing = modelData.id
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            color: ui.border
        }

        IconButton {
            visible: !popup.adding
            Layout.fillWidth: true
            iconName: "plus"
            iconSize: 15
            label: qsTr("New planner")
            onClicked: popup.adding = true
        }

        RowLayout {
            visible: popup.adding
            Layout.fillWidth: true
            spacing: 4
            TextField {
                id: newField
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                placeholderText: qsTr("Planner name")
                font.pixelSize: 13
                maximumLength: 40
                topPadding: 0
                bottomPadding: 0
                onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                onAccepted: create()
                Keys.onEscapePressed: popup.adding = false
                function create() {
                    if (backend.addNotebook(text) !== "") {
                        popup.close()
                        win.toast(qsTr("New planner ready. Fill in its cover."))
                    }
                }
            }
            IconButton {
                iconName: "check"
                tint: theme.accent
                tip: qsTr("Create")
                onClicked: newField.create()
            }
        }
    }
}
