import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Drawer {
    id: drawer
    edge: Qt.RightEdge
    Overlay.modal: Rectangle { color: "#88000000" }
    width: Math.min(400, win.width * 0.9)
    height: win.height
    background: Rectangle {
        color: ui.surface
        Rectangle { width: 1; height: parent.height; color: ui.border }
    }

    onOpened: titleField.forceActiveFocus()

    function setWhen(date, time) {
        dateField.text = date
        timeField.text = time
    }
    function pad(n) { return String(n).padStart(2, "0") }
    function iso(d) { return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) }

    readonly property var sorted: {
        const upcoming = [], past = []
        for (let i = 0; i < backend.reminders.length; ++i)
            (backend.reminders[i].fired ? past : upcoming).push(backend.reminders[i])
        upcoming.sort(function(a, b) { return a.when < b.when ? -1 : 1 })
        past.sort(function(a, b) { return a.when > b.when ? -1 : 1 })
        return upcoming.concat(past)
    }

    component Chip: AbstractButton {
        implicitWidth: chipLabel.implicitWidth + 22
        implicitHeight: 28
        hoverEnabled: true
        background: Rectangle {
            radius: 14
            color: parent.hovered ? ui.hover : "transparent"
            border.color: ui.borderStrong
        }
        contentItem: Text {
            id: chipLabel
            text: parent.text
            color: ui.textMuted
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Icon { name: "bell"; size: 20; color: theme.accent }
            Text {
                Layout.leftMargin: 4
                Layout.fillWidth: true
                text: qsTr("Reminders")
                color: ui.text
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }
            IconButton { iconName: "x"; tip: qsTr("Close"); onClicked: drawer.close() }
        }

        // New reminder form.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: form.implicitHeight + 28
            radius: ui.radius
            color: ui.raised
            border.color: ui.border

            ColumnLayout {
                id: form
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                TextField {
                    id: titleField
                    Layout.fillWidth: true
                    placeholderText: qsTr("What should I remind you of?")
                    onAccepted: addButton.clicked()
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    TextField {
                        id: dateField
                        Layout.fillWidth: true
                        text: backend.defaultReminder()[0]
                        placeholderText: qsTr("Date (YYYY-MM-DD)")
                        inputMask: "9999-99-99"
                    }
                    TextField {
                        id: timeField
                        Layout.preferredWidth: 96
                        text: backend.defaultReminder()[1]
                        placeholderText: qsTr("Time (HH:MM)")
                        inputMask: "99:99"
                    }
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Chip {
                        text: qsTr("In 1 hour")
                        onClicked: {
                            const d = new Date(Date.now() + 3600000)
                            drawer.setWhen(drawer.iso(d), drawer.pad(d.getHours()) + ":" + drawer.pad(d.getMinutes()))
                        }
                    }
                    Chip {
                        text: qsTr("This evening")
                        onClicked: drawer.setWhen(drawer.iso(new Date()), "19:00")
                    }
                    Chip {
                        text: qsTr("Tomorrow morning")
                        onClicked: drawer.setWhen(drawer.iso(new Date(Date.now() + 86400000)), "09:00")
                    }
                    Chip {
                        text: qsTr("On this page")
                        visible: !backend.coverMode
                        onClicked: drawer.setWhen(backend.date, "09:00")
                    }
                }
                AbstractButton {
                    id: addButton
                    Layout.fillWidth: true
                    implicitHeight: 38
                    hoverEnabled: true
                    onClicked: {
                        if (backend.addReminder(titleField.text, dateField.text + " " + timeField.text))
                            titleField.text = ""
                    }
                    background: Rectangle {
                        radius: ui.radiusSm
                        color: theme.accent
                        opacity: parent.hovered ? 0.9 : 1
                    }
                    contentItem: Text {
                        text: qsTr("Add reminder")
                        color: theme.accentForeground
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: listColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: listColumn
                width: parent.width
                spacing: 6

                Column {
                    width: parent.width
                    visible: backend.reminders.length === 0
                    topPadding: 40
                    spacing: 10
                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        name: "bell"
                        size: 32
                        stroke: 1.5
                        color: ui.textFaint
                    }
                    Text {
                        width: parent.width
                        text: qsTr("No reminders yet")
                        color: ui.textMuted
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 13
                    }
                }

                Repeater {
                    model: drawer.sorted

                    delegate: Rectangle {
                        width: parent.width
                        height: 56
                        radius: ui.radiusSm
                        color: rowHover.hovered ? ui.raised : "transparent"
                        opacity: modelData.fired ? 0.55 : 1
                        HoverHandler { id: rowHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 4
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 3
                                Layout.preferredHeight: 34
                                radius: 1.5
                                color: modelData.fired ? ui.borderStrong : theme.accent
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    color: ui.text
                                    font.pixelSize: 14
                                    font.strikeout: modelData.fired
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.time
                                    color: ui.textMuted
                                    font.pixelSize: 11
                                }
                            }
                            IconButton {
                                iconName: "trash"
                                iconSize: 15
                                tint: ui.textMuted
                                danger: true
                                opacity: rowHover.hovered ? 1 : 0
                                tip: qsTr("Delete")
                                onClicked: backend.removeReminder(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
