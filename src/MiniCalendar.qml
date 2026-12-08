import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Month grid for the sidebar. Days with writing get a dot, labelled days
// show their label colours, and a click opens that page.
ColumnLayout {
    id: cal
    spacing: 6

    property int shownYear: Number(backend.date.split("-")[0])
    property int shownMonth: Number(backend.date.split("-")[1]) - 1
    readonly property int coverYear: Number(backend.coverYear)
    readonly property string todayIso: Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property var marks: {
        backend.revision
        backend.labels
        backend.todos
        return backend.monthMarks(shownYear, shownMonth + 1)
    }

    Connections {
        target: backend
        function onDateChanged() {
            cal.shownYear = Number(backend.date.split("-")[0])
            cal.shownMonth = Number(backend.date.split("-")[1]) - 1
        }
    }

    function shift(delta) {
        const next = new Date(shownYear, shownMonth + delta, 1)
        if (next.getFullYear() !== coverYear)
            return
        shownYear = next.getFullYear()
        shownMonth = next.getMonth()
    }
    function iso(day) {
        return shownYear + "-" + String(shownMonth + 1).padStart(2, "0") + "-" + String(day).padStart(2, "0")
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 2
        // The month name opens that month's opening page.
        AbstractButton {
            id: monthButton
            Layout.fillWidth: true
            implicitHeight: 28
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            onClicked: monthIntro.show(cal.shownMonth)
            ToolTip.visible: hovered
            ToolTip.delay: 600
            ToolTip.text: qsTr("Open the month page")
            background: null
            contentItem: Text {
                text: Qt.locale().monthName(cal.shownMonth, Locale.LongFormat) + " " + cal.shownYear
                color: monthButton.hovered ? theme.accent : ui.text
                font.pixelSize: 15
                font.weight: Font.DemiBold
                verticalAlignment: Text.AlignVCenter
            }
        }
        IconButton {
            implicitWidth: 28
            implicitHeight: 28
            iconName: "chevron-left"
            iconSize: 15
            enabled: cal.shownMonth > 0 && cal.shownYear === cal.coverYear
            onClicked: cal.shift(-1)
        }
        IconButton {
            implicitWidth: 28
            implicitHeight: 28
            iconName: "chevron-right"
            iconSize: 15
            enabled: cal.shownMonth < 11 && cal.shownYear === cal.coverYear
            onClicked: cal.shift(1)
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 7
        rowSpacing: 2
        columnSpacing: 0

        Repeater {
            model: 7
            delegate: Text {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                text: Qt.locale().dayName((index + 1) % 7, Locale.ShortFormat).substring(0, 2)
                color: index >= 5 ? ui.textFaint : ui.textMuted
                font.pixelSize: 10
                font.weight: Font.Medium
                bottomPadding: 2
            }
        }

        Repeater {
            model: 42
            delegate: AbstractButton {
                id: cell
                readonly property int offset: (new Date(cal.shownYear, cal.shownMonth, 1).getDay() + 6) % 7
                readonly property int day: index - offset + 1
                readonly property int last: new Date(cal.shownYear, cal.shownMonth + 1, 0).getDate()
                readonly property bool valid: day >= 1 && day <= last
                readonly property string dayIso: valid ? cal.iso(day) : ""
                readonly property bool selected: valid && !backend.coverMode && dayIso === backend.date
                readonly property bool today: valid && dayIso === cal.todayIso
                readonly property var mark: valid && cal.marks.length >= day ? cal.marks[day - 1] : null

                visible: index < 35 || cal.marks.length + offset > 35
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: 34
                enabled: valid
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                onClicked: backend.setDate(dayIso)

                background: Item {
                    Rectangle {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -3
                        width: 28
                        height: 28
                        radius: 14
                        color: cell.selected ? theme.accent : cell.hovered ? ui.hover : "transparent"
                        border.width: cell.today && !cell.selected ? 1.5 : 0
                        border.color: theme.accent
                    }
                }
                contentItem: Item {
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -3
                        text: cell.valid ? cell.day : ""
                        color: cell.selected ? theme.accentForeground
                             : cell.today ? theme.accent
                             : (index % 7) >= 5 ? ui.textMuted : ui.text
                        font.pixelSize: 12
                        font.weight: cell.selected || cell.today ? Font.Bold : Font.Normal
                    }
                    // Label colours, or a plain dot for a page with writing.
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        spacing: 2
                        Repeater {
                            model: cell.mark ? (cell.mark.labels.length ? cell.mark.labels.slice(0, 3)
                                                                        : (cell.mark.used ? [""] : [])) : []
                            delegate: Rectangle {
                                width: 4
                                height: 4
                                radius: 2
                                color: modelData === "" ? ui.textMuted : win.labelColor(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
