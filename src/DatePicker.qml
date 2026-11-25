import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// An on-screen month grid: click a day to open that page, with no keyboard
// needed. Weekday and month names come from the desktop's locale.
Popup {
    id: picker
    width: 340
    height: 366
    modal: true
    focus: true
    padding: 0
    background: Rectangle {
        color: win.chrome
        radius: Math.min(8, theme.radius)
        border.color: "#4a4132"
    }

    property var shown: new Date()

    function isoOf(date) {
        return date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0") +
               "-" + String(date.getDate()).padStart(2, "0")
    }

    function openFor(value) {
        const parts = value.split("-")
        shown = new Date(Number(parts[0]), Number(parts[1]) - 1, 1)
        open()
    }

    function shiftMonth(delta) {
        shown = new Date(shown.getFullYear(), shown.getMonth() + delta, 1)
    }

    function cellDate(index) {
        const first = new Date(shown.getFullYear(), shown.getMonth(), 1)
        const offset = (first.getDay() + 6) % 7 // Monday first
        const day = index - offset + 1
        const last = new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
        return day < 1 || day > last ? null : new Date(shown.getFullYear(), shown.getMonth(), day)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            SmallToolButton { text: "◀"; onClicked: picker.shiftMonth(-1) }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().monthName(picker.shown.getMonth() + 1, Locale.LongFormat) + " " + picker.shown.getFullYear()
                color: "#f2eadb"
                font.family: "Noto Serif, Liberation Serif"
                font.pixelSize: 16
                font.bold: true
            }
            SmallToolButton { text: "▶"; onClicked: picker.shiftMonth(1) }
        }

        Row {
            Layout.fillWidth: true
            Repeater {
                model: 7
                delegate: Label {
                    width: (picker.width - 40) / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName(index + 1, Locale.ShortFormat)
                    color: "#a99e8b"
                    font.pixelSize: 11
                }
            }
        }

        Grid {
            Layout.fillWidth: true
            Layout.fillHeight: true
            rows: 6
            columns: 7
            spacing: 2

            Repeater {
                model: 42
                delegate: Item {
                    width: (picker.width - 40) / 7
                    height: 36
                    property var day: picker.cellDate(index)

                    Rectangle {
                        anchors.fill: parent
                        radius: 4
                        color: day && picker.isoOf(day) === backend.date ? "#8a6a4a" : "transparent"
                        border.color: day && picker.isoOf(day) === Qt.formatDate(new Date(), "yyyy-MM-dd")
                                      ? theme.accent : "transparent"
                        border.width: 1
                    }
                    Label {
                        anchors.centerIn: parent
                        text: day ? day.getDate() : ""
                        color: day && picker.isoOf(day) === backend.date ? "#fff6e4" : "#e6ddcc"
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: day !== null
                        onClicked: {
                            backend.setDate(picker.isoOf(day))
                            picker.close()
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                font.pixelSize: 12
                padding: 4
                text: qsTr("Today")
                onClicked: {
                    backend.goToday()
                    picker.close()
                }
            }
            Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                font.pixelSize: 12
                padding: 4
                text: qsTr("Close")
                onClicked: picker.close()
            }
        }
    }
}
