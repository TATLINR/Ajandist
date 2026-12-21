import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// An on-screen month grid: click a day to open that page, with no keyboard
// needed. Weekday and month names come from the desktop's locale.
Popup {
    id: picker
    width: Math.min(360, win.width - 24)
    height: Math.min(420, win.height - 48)
    modal: true
    focus: true
    padding: 0
    anchors.centerIn: Overlay.overlay

    Overlay.modal: Rectangle { color: "#99000000" }

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 }
    }

    background: Rectangle {
        color: ui.overlay
        radius: ui.radiusLg
        border.color: ui.borderStrong
    }

    property var shown: new Date()
    property int shownYear: shown.getFullYear()
    property int shownMonth: shown.getMonth()
    readonly property var marks: {
        backend.revision
        return backend.monthMarks(shownYear, shownMonth + 1)
    }

    function isoOf(date) {
        return date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0") +
               "-" + String(date.getDate()).padStart(2, "0")
    }

    function openFor(value) {
        const parts = value.split("-")
        const year = Number(backend.coverYear)
        // The picker always opens inside the year chosen on the cover.
        const month = Number(parts[0]) === year ? Number(parts[1]) - 1 : 0
        shown = new Date(year, month, 1)
        open()
    }

    function canShift(delta) {
        const next = new Date(shownYear, shownMonth + delta, 1)
        return next.getFullYear() === Number(backend.coverYear)
    }

    function shiftMonth(delta) {
        if (!canShift(delta))
            return
        shown = new Date(shownYear, shownMonth + delta, 1)
    }

    function cellDate(index, year, month) {
        const first = new Date(year, month, 1)
        const offset = (first.getDay() + 6) % 7 // Monday first
        const day = index - offset + 1
        const last = new Date(year, month + 1, 0).getDate()
        return day < 1 || day > last ? null : new Date(year, month, day)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                // Locale.monthName counts months from zero, so shownMonth maps
                // straight to Ocak..Aralık without shifting a month ahead.
                text: Qt.locale().monthName(picker.shownMonth, Locale.LongFormat) + " " + picker.shownYear
                color: ui.text
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            IconButton { iconName: "chevron-left"; enabled: picker.canShift(-1); onClicked: picker.shiftMonth(-1) }
            IconButton { iconName: "chevron-right"; enabled: picker.canShift(1); onClicked: picker.shiftMonth(1) }
        }

        Row {
            Layout.fillWidth: true
            Repeater {
                model: 7
                delegate: Text {
                    width: (picker.width - 36) / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: Qt.locale().dayName((index + 1) % 7, Locale.ShortFormat)
                    color: index >= 5 ? ui.textFaint : ui.textMuted
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }
        }

        Grid {
            Layout.fillWidth: true
            Layout.fillHeight: true
            rows: 6
            columns: 7

            Repeater {
                model: 42
                delegate: AbstractButton {
                    id: cell
                    width: (picker.width - 36) / 7
                    height: 42
                    property var day: picker.cellDate(index, picker.shownYear, picker.shownMonth)
                    readonly property bool inYear: day !== null &&
                                                   day.getFullYear() === Number(backend.coverYear)
                    readonly property bool selected: day !== null && picker.isoOf(day) === backend.date
                    readonly property bool today: day !== null && picker.isoOf(day) === Qt.formatDate(new Date(), "yyyy-MM-dd")
                    readonly property var mark: day ? picker.marks[day.getDate() - 1] : null
                    enabled: day !== null && inYear
                    hoverEnabled: true
                    onClicked: {
                        backend.setDate(picker.isoOf(day))
                        picker.close()
                    }

                    background: Rectangle {
                        anchors.centerIn: parent
                        width: 36
                        height: 36
                        radius: 18
                        color: cell.selected ? theme.accent : cell.hovered ? ui.hover : "transparent"
                        border.width: cell.today && !cell.selected ? 1.5 : 0
                        border.color: theme.accent
                    }
                    contentItem: Item {
                        Text {
                            anchors.centerIn: parent
                            text: cell.day ? cell.day.getDate() : ""
                            opacity: cell.inYear ? 1 : 0.28
                            color: cell.selected ? theme.accentForeground : cell.today ? theme.accent : ui.text
                            font.pixelSize: 13
                            font.weight: cell.selected || cell.today ? Font.Bold : Font.Normal
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            spacing: 2
                            Repeater {
                                model: cell.mark ? (cell.mark.labels.length ? cell.mark.labels.slice(0, 3)
                                                                            : (cell.mark.used ? [""] : [])) : []
                                delegate: Rectangle {
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: modelData === "" ? (cell.selected ? theme.accentForeground : ui.textMuted)
                                                            : win.labelColor(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Item { Layout.fillWidth: true }
            IconButton {
                label: qsTr("Close")
                tint: ui.textMuted
                onClicked: picker.close()
            }
            AbstractButton {
                implicitWidth: todayText.implicitWidth + 32
                implicitHeight: 34
                hoverEnabled: true
                onClicked: {
                    backend.goToday()
                    picker.close()
                }
                background: Rectangle {
                    radius: 17
                    color: theme.accent
                    opacity: parent.hovered ? 0.9 : 1
                }
                contentItem: Text {
                    id: todayText
                    text: qsTr("Today")
                    color: theme.accentForeground
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
