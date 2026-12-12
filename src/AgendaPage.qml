import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

Item {
    id: page

    // A copy of the slots lives here so typing never rebuilds the delegates;
    // changing the day or editing the schedule reloads both arrays cleanly.
    property var rows: backend.slotTexts
    property var times: backend.slotTimes

    function reloadSchedule() {
        times = backend.slotTimes
        rows = backend.slotTexts
    }

    function toMinutes(hhmm) {
        const parts = String(hhmm || "00:00").split(":")
        return Number(parts[0]) * 60 + Number(parts[1] || 0)
    }

    // The largest writing size still needs a full-height row; on a short window
    // the list scrolls instead of clipping the last hours.
    readonly property int slotHeight: Math.max(win.compact ? 34 : 42,
                                               Math.ceil(win.textSize * 1.5) + 8)

    // On today's page the current hour gets a quiet highlight.
    property int nowMinutes: {
        const d = new Date()
        return d.getHours() * 60 + d.getMinutes()
    }
    readonly property bool isToday: backend.date === Qt.formatDate(new Date(), "yyyy-MM-dd")
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            const d = new Date()
            page.nowMinutes = d.getHours() * 60 + d.getMinutes()
        }
    }

    Connections {
        target: backend
        function onPageChanged() { page.reloadSchedule() }
        function onAgendaConfigChanged() { page.reloadSchedule() }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 4

        // Compact schedule bar: shows active range and opens the hours editor.
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 6

            AbstractButton {
                id: hoursBtn
                objectName: "agendaHoursButton"
                implicitHeight: 26
                implicitWidth: hoursBtnRow.implicitWidth + 16
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                ToolTip.visible: hovered && !hoursPopup.opened
                ToolTip.delay: 400
                ToolTip.text: qsTr("Edit agenda hours")
                onClicked: hoursPopup.opened ? hoursPopup.close() : hoursPopup.open()
                background: Rectangle {
                    radius: 13
                    color: hoursPopup.opened ? Qt.alpha(theme.accent, 0.16)
                         : hoursBtn.hovered ? Qt.rgba(0.5, 0.45, 0.35, win.darkPage ? 0.16 : 0.10)
                         : "transparent"
                }
                contentItem: Row {
                    id: hoursBtnRow
                    anchors.centerIn: parent
                    spacing: 5
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "agenda"
                        size: 13
                        color: win.inkSoft
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(backend.agendaStartHour).padStart(2, "0") + ":00 – "
                              + String(backend.agendaEndHour).padStart(2, "0") + ":00"
                              + (backend.agendaStepMinutes === 30 ? " · 30 " + qsTr("min") : "")
                        color: win.inkSoft
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "chevron-down"
                        size: 11
                        color: win.inkSoft
                    }
                }

                Popup {
                    id: hoursPopup
                    objectName: "agendaHoursPopup"
                    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                    y: parent.height + 6
                    x: 0
                    width: 276
                    padding: 12
                    background: Rectangle {
                        radius: ui.radius
                        color: ui.overlay
                        border.color: ui.borderStrong
                    }
                    contentItem: ColumnLayout {
                        spacing: 10

                        Text {
                            text: qsTr("Agenda hours")
                            color: ui.text
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }

                        // Quick schedule presets.
                        Grid {
                            columns: 2
                            columnSpacing: 6
                            rowSpacing: 6
                            Layout.fillWidth: true
                            Repeater {
                                model: [
                                    { label: "08:00 – 20:00", s: 8, e: 20 },
                                    { label: "08:00 – 23:00", s: 8, e: 23 },
                                    { label: "06:00 – 23:00", s: 6, e: 23 },
                                    { label: "00:00 – 23:00", s: 0, e: 23 }
                                ]
                                delegate: AbstractButton {
                                    readonly property bool active: backend.agendaStartHour === modelData.s
                                                                   && backend.agendaEndHour === modelData.e
                                    width: 122
                                    height: 28
                                    hoverEnabled: true
                                    onClicked: backend.setAgendaHours(modelData.s, modelData.e, backend.agendaStepMinutes)
                                    background: Rectangle {
                                        radius: 7
                                        color: parent.active ? Qt.alpha(theme.accent, 0.22)
                                             : parent.hovered ? ui.hover : ui.raised
                                        border.color: parent.active ? theme.accent : ui.border
                                    }
                                    contentItem: Text {
                                        text: modelData.label
                                        color: parent.active ? ui.text : ui.textBody
                                        font.pixelSize: 11
                                        font.weight: parent.active ? Font.DemiBold : Font.Normal
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }

                        // Start / end hour steppers.
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Start hour")
                                color: ui.textBody
                                font.pixelSize: 12
                            }
                            IconButton {
                                implicitWidth: 26; implicitHeight: 26
                                label: "−"
                                enabled: backend.agendaStartHour > 0
                                onClicked: backend.setAgendaHours(backend.agendaStartHour - 1, backend.agendaEndHour, backend.agendaStepMinutes)
                            }
                            Text {
                                Layout.preferredWidth: 44
                                horizontalAlignment: Text.AlignHCenter
                                text: String(backend.agendaStartHour).padStart(2, "0") + ":00"
                                color: ui.text
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            IconButton {
                                implicitWidth: 26; implicitHeight: 26
                                label: "+"
                                enabled: backend.agendaStartHour + 1 < backend.agendaEndHour
                                onClicked: backend.setAgendaHours(backend.agendaStartHour + 1, backend.agendaEndHour, backend.agendaStepMinutes)
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("End hour")
                                color: ui.textBody
                                font.pixelSize: 12
                            }
                            IconButton {
                                implicitWidth: 26; implicitHeight: 26
                                label: "−"
                                enabled: backend.agendaEndHour - 1 > backend.agendaStartHour
                                onClicked: backend.setAgendaHours(backend.agendaStartHour, backend.agendaEndHour - 1, backend.agendaStepMinutes)
                            }
                            Text {
                                Layout.preferredWidth: 44
                                horizontalAlignment: Text.AlignHCenter
                                text: String(backend.agendaEndHour).padStart(2, "0") + ":00"
                                color: ui.text
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            IconButton {
                                implicitWidth: 26; implicitHeight: 26
                                label: "+"
                                enabled: backend.agendaEndHour < 23
                                onClicked: backend.setAgendaHours(backend.agendaStartHour, backend.agendaEndHour + 1, backend.agendaStepMinutes)
                            }
                        }

                        // Step interval (1 hour vs 30 min).
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Interval")
                                color: ui.textBody
                                font.pixelSize: 12
                            }
                            Repeater {
                                model: [
                                    { label: qsTr("1 hour"), mins: 60 },
                                    { label: qsTr("30 min"), mins: 30 }
                                ]
                                delegate: AbstractButton {
                                    readonly property bool active: backend.agendaStepMinutes === modelData.mins
                                    implicitWidth: 64
                                    implicitHeight: 26
                                    hoverEnabled: true
                                    onClicked: backend.setAgendaHours(backend.agendaStartHour, backend.agendaEndHour, modelData.mins)
                                    background: Rectangle {
                                        radius: 7
                                        color: parent.active ? Qt.alpha(theme.accent, 0.22)
                                             : parent.hovered ? ui.hover : ui.raised
                                        border.color: parent.active ? theme.accent : ui.border
                                    }
                                    contentItem: Text {
                                        text: modelData.label
                                        color: parent.active ? ui.text : ui.textBody
                                        font.pixelSize: 11
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: ui.border
                        }

                        // Add a custom HH:MM slot on this page.
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            TextField {
                                id: customTimeInput
                                Layout.fillWidth: true
                                implicitHeight: 32
                                placeholderText: qsTr("Add time (HH:MM)")
                                font.pixelSize: 12
                                color: ui.text
                                onAccepted: addTimeBtn.clicked()
                            }
                            IconButton {
                                id: addTimeBtn
                                implicitWidth: 32; implicitHeight: 32
                                iconName: "plus"
                                tip: qsTr("Add time")
                                onClicked: {
                                    if (backend.addCustomSlot(customTimeInput.text))
                                        customTimeInput.text = ""
                                }
                            }
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                visible: !win.compact
                text: qsTr("Click any time to edit")
                color: win.inkSoft
                opacity: 0.65
                font.pixelSize: 11
            }
        }

        Flickable {
            id: agendaFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: slots.implicitHeight + 20
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: slots
                x: 0
                y: 2
                width: agendaFlick.width - 8
                spacing: 0

                Repeater {
                    model: page.times

                    delegate: Item {
                        id: row
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: page.slotHeight
                        readonly property string slotTime: modelData
                        readonly property int slotMins: page.toMinutes(slotTime)
                        readonly property int nextMins: (index + 1 < page.times.length)
                                                        ? page.toMinutes(page.times[index + 1])
                                                        : slotMins + backend.agendaStepMinutes
                        readonly property bool current: page.isToday
                                                        && page.nowMinutes >= slotMins
                                                        && page.nowMinutes < nextMins
                        property bool editingTime: false

                        Rectangle {
                            anchors.fill: parent
                            anchors.bottomMargin: 1
                            radius: 6
                            color: row.current ? Qt.alpha(theme.accent, win.darkPage ? 0.12 : 0.08)
                                 : rowHover.hovered ? Qt.rgba(0.5, 0.4, 0.3, win.darkPage ? 0.10 : 0.06)
                                 : "transparent"
                        }
                        HoverHandler { id: rowHover }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 4
                            spacing: 10

                            // Clickable / inline-editable time label.
                            Item {
                                Layout.preferredWidth: win.compact ? 44 : 52
                                Layout.fillHeight: true

                                Text {
                                    visible: !row.editingTime
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: row.slotTime
                                    color: row.current ? win.ink : win.inkSoft
                                    font.family: ui.font
                                    font.pixelSize: Math.max(11, win.textSize - 3)
                                    font.weight: row.current ? Font.Bold : Font.Medium
                                    font.features: { "tnum": 1 }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    visible: !row.editingTime
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        row.editingTime = true
                                        timeInput.text = row.slotTime
                                        timeInput.forceActiveFocus()
                                        timeInput.selectAll()
                                    }
                                }
                                TextInput {
                                    id: timeInput
                                    visible: row.editingTime
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    color: win.ink
                                    selectionColor: theme.accent
                                    selectedTextColor: theme.accentForeground
                                    font.family: ui.font
                                    font.pixelSize: Math.max(11, win.textSize - 3)
                                    font.weight: Font.DemiBold
                                    maximumLength: 5
                                    function commit() {
                                        if (!row.editingTime)
                                            return
                                        row.editingTime = false
                                        backend.setSlotTime(index, text)
                                    }
                                    onAccepted: commit()
                                    onEditingFinished: commit()
                                    Keys.onEscapePressed: { row.editingTime = false }
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: row.current ? 2 : 1
                                Layout.fillHeight: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                radius: 1.5
                                color: row.current ? theme.accent : win.rule
                            }
                            TextEdit {
                                id: slotEdit
                                objectName: "agendaSlot"
                                // Lets the color/style palette store this slot's rich text
                                // back into the right row.
                                property int slotIndex: index
                                property bool loading: false

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                textFormat: TextEdit.RichText
                                wrapMode: TextEdit.NoWrap
                                clip: true
                                selectByMouse: true
                                persistentSelection: true
                                verticalAlignment: Text.AlignVCenter
                                color: win.textColor
                                selectedTextColor: theme.accentForeground
                                selectionColor: theme.accent
                                font.family: win.textFont
                                font.italic: win.textItalic
                                font.pixelSize: win.textSize
                                leftPadding: 0
                                rightPadding: 0
                                topPadding: 0
                                bottomPadding: 0
                                function focusNextRow(back) {
                                    const next = slotEdit.nextItemInFocusChain(!back)
                                    if (next)
                                        next.forceActiveFocus()
                                }
                                Keys.onReturnPressed: function(event) {
                                    event.accepted = true
                                    focusNextRow(false)
                                }
                                Keys.onEnterPressed: function(event) {
                                    event.accepted = true
                                    focusNextRow(false)
                                }
                                Keys.onTabPressed: function(event) {
                                    event.accepted = true
                                    focusNextRow(Boolean(event.modifiers & Qt.ShiftModifier))
                                }

                                function loadSlot() {
                                    loading = true
                                    backend.applySlotText(slotIndex, textDocument)
                                    loading = false
                                }
                                Component.onCompleted: loadSlot()
                                Connections {
                                    target: backend
                                    function onPageChanged() { slotEdit.loadSlot() }
                                }
                                onTextChanged: {
                                    if (!loading)
                                        backend.storeSlotText(slotIndex, textDocument)
                                }
                                onSelectedTextChanged: {
                                    if (selectedText.length > 0) {
                                        win.activeNoteEdit = slotEdit
                                        win.rememberNoteSelection(slotEdit, selectionStart,
                                                                  selectionEnd, selectedText)
                                    }
                                }
                                onCursorPositionChanged: {
                                    if (selectedText.length === 0
                                        && win.colorSelTarget === slotEdit)
                                        win.clearNoteSelection()
                                }
                                onActiveFocusChanged: {
                                    if (activeFocus)
                                        win.activeNoteEdit = slotEdit
                                }

                                Label {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: slotEdit.length === 0
                                    text: qsTr("Write your plan...")
                                    color: win.inkSoft
                                    opacity: rowHover.hovered || slotEdit.activeFocus ? 0.75 : 0.0
                                    font.family: slotEdit.font.family
                                    font.italic: slotEdit.font.italic
                                    font.pixelSize: slotEdit.font.pixelSize
                                    elide: Text.ElideRight
                                }
                            }

                            IconButton {
                                visible: rowHover.hovered && page.times.length > 1
                                implicitWidth: 24
                                implicitHeight: 24
                                iconName: "x"
                                danger: true
                                tip: qsTr("Remove time slot")
                                onClicked: backend.removeSlot(index)
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: win.compact ? 54 : 64
                            height: 1
                            color: win.rule
                            opacity: 0.8
                        }
                    }
                }
            }

            ScrollBar.vertical: ScrollBar { }
        }
    }
}
