import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Drawer {
    id: drawer
    edge: Qt.RightEdge
    width: Math.min(390, win.width * 0.9)
    height: win.height
    background: Rectangle { color: win.chrome }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: qsTr("Reminders")
                font.pixelSize: 20
                font.bold: true
                Layout.fillWidth: true
            }
            SmallToolButton { text: "✕"; onClicked: drawer.close() }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#4a4132" }

        TextField {
            id: titleField
            Layout.fillWidth: true
            placeholderText: qsTr("Title")
        }
        RowLayout {
            Layout.fillWidth: true
            TextField {
                id: dateField
                Layout.fillWidth: true
                text: backend.defaultReminder()[0]
                placeholderText: qsTr("Date (YYYY-MM-DD)")
            }
            TextField {
                id: timeField
                Layout.preferredWidth: 110
                text: backend.defaultReminder()[1]
                placeholderText: qsTr("Time (HH:MM)")
            }
        }
        Button {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            font.pixelSize: 12
            padding: 4
            text: qsTr("Add reminder")
            onClicked: {
                if (backend.addReminder(titleField.text, dateField.text + " " + timeField.text))
                    titleField.text = ""
            }
        }

        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: listColumn.implicitHeight

            Column {
                id: listColumn
                width: parent.width
                spacing: 6

                Label {
                    width: parent.width
                    visible: backend.reminders.length === 0
                    text: qsTr("No reminders yet")
                    color: "#a99e8b"
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: 24
                }

                Repeater {
                    model: backend.reminders

                    delegate: Rectangle {
                        width: parent.width
                        height: 52
                        radius: Math.min(4, theme.radius)
                        color: "#302b22"

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            Label {
                                text: modelData.time
                                color: theme.accent
                                font.pixelSize: 12
                            }
                            Label {
                                Layout.fillWidth: true
                                text: modelData.title
                                color: modelData.fired ? "#8f8576" : "#f0e8da"
                                elide: Text.ElideRight
                            }
                            SmallToolButton {
                                text: "✕"
                                onClicked: backend.removeReminder(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
