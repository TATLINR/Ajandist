import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Ctrl+F: search every day of the open planner. Type, move with the arrow
// keys, Enter (or a click) turns to that day.
Popup {
    id: panel
    objectName: "searchPanel"
    width: Math.min(560, parent ? parent.width - 40 : 560)
    height: Math.min(520, parent ? parent.height - 120 : 520)
    x: parent ? (parent.width - width) / 2 : 0
    y: 72
    modal: true
    focus: true
    padding: 0

    property var hits: []
    property int current: 0

    Overlay.modal: Rectangle { color: "#80000000" }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 }
        NumberAnimation { property: "y"; from: 60; to: 72; duration: 180; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 }
    }

    onOpened: {
        field.selectAll()
        field.forceActiveFocus()
        run()
    }

    function run() {
        hits = backend.search(field.text)
        current = 0
    }

    function go(index) {
        if (index < 0 || index >= hits.length)
            return
        const day = hits[index].date
        close()
        if (backend.coverMode)
            backend.openNotebook()
        backend.setDate(day)
    }

    function escapeHtml(text) {
        return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    // The snippet with the searched words in bold.
    function marked(snippet) {
        const needle = field.text.trim().toLocaleLowerCase("tr")
        const at = snippet.toLocaleLowerCase("tr").indexOf(needle)
        if (needle.length === 0 || at < 0)
            return escapeHtml(snippet)
        return escapeHtml(snippet.slice(0, at)) + "<b>"
             + escapeHtml(snippet.slice(at, at + needle.length)) + "</b>"
             + escapeHtml(snippet.slice(at + needle.length))
    }

    function kindLabel(hit) {
        if (hit.kind === "hour")
            return hit.detail
        if (hit.kind === "task")
            return qsTr("Task")
        return qsTr("Note")
    }

    Timer {
        id: debounce
        interval: 140
        onTriggered: panel.run()
    }

    background: Rectangle {
        color: ui.overlay
        radius: ui.radiusLg
        border.color: ui.borderStrong
    }

    contentItem: ColumnLayout {
        spacing: 0

        // Search field.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            Icon {
                id: glass
                anchors.left: parent.left
                anchors.leftMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 18
                color: ui.textMuted
            }
            TextInput {
                id: field
                objectName: "searchField"
                anchors.left: glass.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                color: ui.text
                font.pixelSize: 16
                selectByMouse: true
                selectionColor: theme.accent
                selectedTextColor: theme.accentForeground
                clip: true
                onTextEdited: debounce.restart()
                Keys.onDownPressed: panel.current = Math.min(panel.current + 1, panel.hits.length - 1)
                Keys.onUpPressed: panel.current = Math.max(panel.current - 1, 0)
                Keys.onReturnPressed: panel.go(panel.current)
                Keys.onEnterPressed: panel.go(panel.current)
                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: field.text.length === 0
                    text: qsTr("Search notes, hours and tasks")
                    color: ui.textMuted
                    font: field.font
                }
            }
        }
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: ui.border }

        // Results.
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 6
            clip: true
            model: panel.hits
            currentIndex: panel.current
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            ScrollBar.vertical: ScrollBar {}
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

            delegate: AbstractButton {
                id: row
                width: ListView.view.width
                height: 58
                hoverEnabled: true
                onClicked: panel.go(index)
                onHoveredChanged: if (hovered) panel.current = index
                background: Rectangle {
                    radius: ui.radiusSm
                    color: index === panel.current ? ui.hover : "transparent"
                }
                contentItem: ColumnLayout {
                    spacing: 3
                    RowLayout {
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        spacing: 8
                        Text {
                            text: modelData.day
                            color: ui.text
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: panel.kindLabel(modelData)
                            color: ui.textMuted
                            font.pixelSize: 12
                        }
                        Item { Layout.fillWidth: true }
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        text: panel.marked(modelData.snippet)
                        textFormat: Text.StyledText
                        color: ui.textBody
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: panel.hits.length === 0
                text: field.text.trim().length < 2 ? qsTr("Type at least two letters.")
                                                    : qsTr("Nothing found in this planner.")
                color: ui.textMuted
                font.pixelSize: 13
            }
        }

        // Footer hint.
        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: ui.border }
        Text {
            Layout.fillWidth: true
            Layout.margins: 10
            Layout.leftMargin: 18
            text: panel.hits.length >= 100 ? qsTr("Showing the first 100 results.")
                                           : qsTr("↑ ↓ to move, Enter to open, Esc to close")
            color: ui.textMuted
            font.pixelSize: 11
        }
    }
}
