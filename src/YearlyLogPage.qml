import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Yearly Log page (3 months side by side per sheet, matching a linear yearly
// notebook index). Spread 0 shows Jan–Jun (Jan-Mar left, Apr-Jun right),
// spread 1 shows Jul–Dec, and spread 2+ holds optional extra yearly log sheets.
Item {
    id: root
    objectName: "yearlyLogPage"

    // 0 = left page of current yearly spread, 1 = right page.
    property int pageSlot: 0
    readonly property int activeYear: Number(backend.coverYear) || 2026
    readonly property int pageIndex: backend.yearlySpread * 2 + pageSlot
    readonly property bool isStandardMonthPage: pageIndex >= 0 && pageIndex < 4
    readonly property int extraIndex: pageIndex - 4
    readonly property bool hasExtraPage: !isStandardMonthPage && extraIndex >= 0
                                         && extraIndex < backend.yearlyExtraPages.length
    readonly property var extraPage: hasExtraPage ? backend.yearlyExtraPages[extraIndex] : null

    readonly property var monthNames: [
        qsTr("January"), qsTr("February"), qsTr("March"), qsTr("April"),
        qsTr("May"), qsTr("June"), qsTr("July"), qsTr("August"),
        qsTr("September"), qsTr("October"), qsTr("November"), qsTr("December")
    ]
    // 1 = Monday .. 7 = Sunday
    readonly property var weekdayLetters: [
        qsTr("W1"), qsTr("W2"), qsTr("W3"), qsTr("W4"), qsTr("W5"), qsTr("W6"), qsTr("W7")
    ]

    function monthKey(month, day) {
        const mm = month < 10 ? "0" + month : String(month)
        const dd = day < 10 ? "0" + day : String(day)
        return mm + "-" + dd
    }

    function entryFor(month, day) {
        const entries = backend.yearlyEntries
        if (!entries)
            return null
        return entries[monthKey(month, day)] || null
    }

    function entryText(month, day) {
        const e = entryFor(month, day)
        return e && e.text ? e.text : ""
    }

    function entryColor(month, day) {
        const e = entryFor(month, day)
        return e && e.color ? e.color : ""
    }

    // Empty right-slot invitation on extra yearly spreads with odd count.
    Item {
        anchors.fill: parent
        visible: !root.isStandardMonthPage && !root.hasExtraPage

        Column {
            anchors.centerIn: parent
            spacing: 12
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Add another yearly page")
                color: win.inkSoft
                font.family: ui.display
                font.pixelSize: 20
            }
            AbstractButton {
                id: addExtraYearlyBtn
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: addExtraYearlyRow.implicitWidth + 30
                implicitHeight: 38
                hoverEnabled: true
                onClicked: backend.addYearlyExtraPage()
                background: Rectangle {
                    radius: 19
                    color: addExtraYearlyBtn.hovered ? Qt.alpha(win.ink, 0.14) : Qt.alpha(win.ink, 0.08)
                    border.color: win.rule
                }
                contentItem: Row {
                    id: addExtraYearlyRow
                    anchors.centerIn: parent
                    spacing: 6
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "plus"
                        size: 14
                        color: win.ink
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("New yearly page")
                        color: win.ink
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    // ── Standard 3-Month Linear Yearly Page (Jan-Mar, Apr-Jun, Jul-Sep, Oct-Dec) ──
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: 14
        anchors.bottomMargin: 12
        spacing: 6
        visible: root.isStandardMonthPage

        // Year heading centered like a printed journal, with quiet in-page highlight dots & "+" on the right page
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 30

            Text {
                anchors.centerIn: parent
                text: backend.coverYear
                color: win.ink
                font.family: ui.display
                font.pixelSize: 22
                font.weight: Font.Bold
            }

            Row {
                visible: root.pageSlot === 1 || !win.spread
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Repeater {
                    model: win.yearlyBrushColors
                    delegate: Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 13
                        height: 13
                        radius: 6.5
                        color: modelData
                        border.color: win.yearlyBrushColor === modelData ? win.ink : Qt.alpha(win.inkSoft, 0.45)
                        border.width: win.yearlyBrushColor === modelData ? 1.8 : 1
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.yearlyBrushColor = modelData
                            ToolTip.visible: containsMouse
                            ToolTip.delay: 400
                            ToolTip.text: qsTr("Row highlight colour")
                        }
                    }
                }

                IconButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    iconName: "plus"
                    iconSize: 12
                    tint: win.inkSoft
                    tip: qsTr("New yearly page")
                    onClicked: backend.addYearlyExtraPage()
                }
            }
        }

        // Scrollable 3-column month index (fits on tall screens, scrolls smoothly on compact ones)
        Flickable {
            id: monthFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: Math.max(height, monthCols.implicitHeight)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            RowLayout {
                id: monthCols
                width: monthFlick.width
                height: Math.max(monthFlick.height, implicitHeight)
                spacing: 10

                Repeater {
                    model: root.isStandardMonthPage ? 3 : 0
                    delegate: ColumnLayout {
                        id: monthCol
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignTop
                        spacing: 0

                        readonly property int monthNum: root.pageIndex * 3 + index + 1
                        readonly property int daysCount: backend.daysInYearMonth(root.activeYear, monthNum)
                        readonly property real rowH: Math.max(18.5, Math.floor((monthFlick.height - 26) / 31))

                        // Month title header
                        Text {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22
                            text: root.monthNames[monthCol.monthNum - 1]
                            color: win.ink
                            font.family: ui.serif
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            verticalAlignment: Text.AlignVCenter
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1.5
                            color: win.inkSoft
                            opacity: 0.45
                        }

                        Repeater {
                            model: 31
                            delegate: Item {
                                id: dayRow
                                Layout.fillWidth: true
                                Layout.preferredHeight: monthCol.rowH
                                readonly property int dayNum: index + 1
                                readonly property bool validDay: dayNum <= monthCol.daysCount
                                readonly property int weekday: validDay ? backend.weekdayOfDate(root.activeYear, monthCol.monthNum, dayNum) : 1
                                readonly property bool isWeekend: weekday >= 6
                                readonly property string rowColor: validDay ? root.entryColor(monthCol.monthNum, dayNum) : ""
                                readonly property string savedText: validDay ? root.entryText(monthCol.monthNum, dayNum) : ""

                                function toggleHighlight() {
                                    if (!validDay)
                                        return
                                    const brush = win.yearlyBrushColor
                                    if (!brush || rowColor.toLowerCase() === brush.toLowerCase())
                                        backend.setYearlyColor(monthCol.monthNum, dayNum, "")
                                    else
                                        backend.setYearlyColor(monthCol.monthNum, dayNum, brush)
                                }

                                // Pastel highlight strip behind the row (just like the highlighted book titles in the photo!)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.topMargin: 1
                                    anchors.bottomMargin: 1
                                    radius: 3
                                    visible: dayRow.validDay && dayRow.rowColor !== ""
                                    color: dayRow.rowColor !== "" ? dayRow.rowColor : "transparent"
                                    opacity: win.darkPage ? 0.34 : 0.62
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 3
                                    visible: dayRow.validDay

                                    // Day number + 2-letter weekday (Pt, Sa, Ça, Pe, Cu, Ct, Pa); clicking toggles pastel highlight!
                                    Item {
                                        Layout.preferredWidth: 36
                                        Layout.fillHeight: true

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 3
                                            Text {
                                                width: 15
                                                horizontalAlignment: Text.AlignRight
                                                text: String(dayRow.dayNum)
                                                color: dayRow.isWeekend ? (win.darkPage ? ui.foil : ui.cloth) : win.inkSoft
                                                font.pixelSize: 10
                                                font.weight: dayRow.isWeekend ? Font.DemiBold : Font.Normal
                                                font.features: { "tnum": 1 }
                                            }
                                            Text {
                                                width: 16
                                                text: root.weekdayLetters[dayRow.weekday - 1]
                                                color: dayRow.isWeekend ? (win.darkPage ? ui.foil : ui.cloth) : Qt.alpha(win.inkSoft, 0.80)
                                                font.pixelSize: 9
                                                font.weight: dayRow.isWeekend ? Font.DemiBold : Font.Medium
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dayRow.toggleHighlight()
                                            ToolTip.visible: containsMouse
                                            ToolTip.delay: 500
                                            ToolTip.text: qsTr("Click to highlight row")
                                        }
                                    }

                                    // Inline editable text for the day's yearly entry
                                    TextInput {
                                        id: dayInput
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: dayRow.savedText
                                        color: win.ink
                                        selectionColor: theme.accent
                                        selectedTextColor: theme.accentForeground
                                        font.family: win.textFont
                                        font.pixelSize: 11
                                        selectByMouse: true
                                        clip: true
                                        onTextEdited: backend.setYearlyText(monthCol.monthNum, dayRow.dayNum, text)
                                        MouseArea {
                                            anchors.fill: parent
                                            acceptedButtons: Qt.RightButton
                                            onClicked: dayRow.toggleHighlight()
                                        }
                                        Connections {
                                            target: backend
                                            function onTrackersChanged() {
                                                const fresh = root.entryText(monthCol.monthNum, dayRow.dayNum)
                                                if (!dayInput.activeFocus && dayInput.text !== fresh)
                                                    dayInput.text = fresh
                                            }
                                        }
                                    }
                                }

                                // Crisp ruled hairline under each day
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    visible: dayRow.validDay
                                    color: dayInput.activeFocus ? win.inkSoft : win.rule
                                    opacity: dayInput.activeFocus ? 0.9 : 0.75
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Optional Extra Yearly Log Page (Page 5+, for overflow / extra yearly tracking!) ──
    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 18
        anchors.bottomMargin: 16
        spacing: 8
        visible: root.hasExtraPage

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 38

            TextInput {
                id: extraTitleInput
                anchors.centerIn: parent
                width: Math.min(parent.width - 70, Math.max(180, implicitWidth + 16))
                horizontalAlignment: TextInput.AlignHCenter
                text: root.extraPage && root.extraPage.title
                      ? root.extraPage.title
                      : qsTr("Yearly Log") + " · " + backend.coverYear
                color: win.ink
                selectionColor: theme.accent
                selectedTextColor: theme.accentForeground
                font.family: ui.display
                font.pixelSize: 22
                font.weight: Font.Bold
                selectByMouse: true
                onEditingFinished: backend.setYearlyExtraTitle(root.extraIndex, text.trim())
            }

            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 26
                implicitHeight: 26
                iconName: "trash"
                iconSize: 13
                tint: win.inkSoft
                danger: true
                tip: qsTr("Remove page")
                onClicked: backend.removeYearlyExtraPage(root.extraIndex)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1.5
            color: win.rule
        }

        Flickable {
            id: extraFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: Math.max(height, extraCol.implicitHeight)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: extraCol
                width: extraFlick.width
                spacing: 0

                Repeater {
                    model: root.hasExtraPage ? 31 : 0
                    delegate: Item {
                        id: extraRow
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(22, Math.floor(extraFlick.height / 24))
                        readonly property var rowData: {
                            if (!root.extraPage || !root.extraPage.rows || index >= root.extraPage.rows.length)
                                return ({})
                            return root.extraPage.rows[index] || ({})
                        }
                        readonly property string rowLabel: rowData.label || ""
                        readonly property string rowText: rowData.text || ""
                        readonly property string rowColor: rowData.color || ""

                        function toggleRowHighlight() {
                            const brush = win.yearlyBrushColor
                            const nextCol = (!brush || rowColor.toLowerCase() === brush.toLowerCase()) ? "" : brush
                            backend.setYearlyExtraRow(root.extraIndex, index, extraLabelInput.text, extraTextInput.text, nextCol)
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            anchors.bottomMargin: 1
                            radius: 3
                            visible: extraRow.rowColor !== ""
                            color: extraRow.rowColor !== "" ? extraRow.rowColor : "transparent"
                            opacity: win.darkPage ? 0.34 : 0.62
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 8

                            Text {
                                Layout.preferredWidth: 22
                                horizontalAlignment: Text.AlignRight
                                text: String(index + 1)
                                color: win.inkSoft
                                font.pixelSize: 10
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: extraRow.toggleRowHighlight()
                                    ToolTip.visible: containsMouse
                                    ToolTip.delay: 500
                                    ToolTip.text: qsTr("Click to highlight row")
                                }
                            }

                            TextInput {
                                id: extraLabelInput
                                Layout.preferredWidth: 74
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                text: extraRow.rowLabel
                                color: win.inkSoft
                                font.pixelSize: 11
                                selectByMouse: true
                                clip: true
                                onTextEdited: backend.setYearlyExtraRow(root.extraIndex, index, text, extraTextInput.text, extraRow.rowColor)
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: extraLabelInput.text.length === 0 && !extraLabelInput.activeFocus && index === 0
                                    text: qsTr("Date / tag")
                                    color: Qt.alpha(win.inkSoft, 0.55)
                                    font.pixelSize: 10
                                }
                            }

                            TextInput {
                                id: extraTextInput
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                verticalAlignment: TextInput.AlignVCenter
                                text: extraRow.rowText
                                color: win.ink
                                font.family: win.textFont
                                font.pixelSize: 12
                                selectByMouse: true
                                clip: true
                                onTextEdited: backend.setYearlyExtraRow(root.extraIndex, index, extraLabelInput.text, text, extraRow.rowColor)
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: extraTextInput.activeFocus ? win.inkSoft : win.rule
                            opacity: 0.75
                        }
                    }
                }
            }
        }
    }
}
