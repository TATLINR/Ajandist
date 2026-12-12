import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Left column: planner switcher, the month, then the open day's tasks,
// labels and the reminders that are coming up. Flat sections, no cards.
Rectangle {
    id: side
    color: ui.sunk
    clip: true
    readonly property bool dayVisible: !backend.coverMode && !win.inFrontSection

    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: ui.border
    }

    component SectionTitle: RowLayout {
        property alias text: titleText.text
        property alias trailing: trailingText.text
        Layout.fillWidth: true
        Layout.topMargin: 6
        Text {
            id: titleText
            Layout.fillWidth: true
            color: ui.text
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Text {
            id: trailingText
            visible: text !== ""
            color: ui.textMuted
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }
    }

    component Rule: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        Layout.topMargin: 10
        Layout.bottomMargin: 10
        color: ui.border
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.rightMargin: 1
        spacing: 0

        // ── Planner switcher ───────────────────────────────────────────
        AbstractButton {
            id: notebookButton
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            Layout.margins: 8
            Layout.bottomMargin: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            onClicked: notebookPopup.opened ? notebookPopup.close() : notebookPopup.open()
            background: Rectangle {
                radius: ui.radius
                color: notebookPopup.opened ? ui.pressed : notebookButton.hovered ? ui.hover : "transparent"
            }
            contentItem: RowLayout {
                spacing: 10
                // The cover in miniature: burgundy cloth, gold mark.
                Rectangle {
                    Layout.leftMargin: 8
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 32
                    radius: 3
                    color: ui.cloth
                    Image {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: "qrc:/icons/emblem.png"
                        sourceSize: Qt.size(60, 60)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: backend.notebookName
                    color: ui.text
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Icon {
                    Layout.rightMargin: 10
                    name: "chevron-down"
                    size: 15
                    color: ui.textMuted
                    rotation: notebookPopup.opened ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                }
            }

            NotebookPopup {
                id: notebookPopup
                x: 0
                y: parent.height + 4
                width: parent.width
            }
        }

        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: sections.implicitHeight + 32
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: sections
                x: 18
                y: 14
                width: flick.width - 36
                spacing: 6

                MiniCalendar { Layout.fillWidth: true }

                // ── Front-matter trackers (Yearly Log & Habit Tracker) ──
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 6

                    AbstractButton {
                        id: sideYearlyBtn
                        Layout.fillWidth: true
                        implicitHeight: 32
                        hoverEnabled: true
                        onClicked: {
                            win.trackerSingleSlot = 0
                            backend.openFrontSection("yearly", backend.yearlySpread)
                        }
                        background: Rectangle {
                            radius: ui.radiusSm
                            color: backend.frontSection === "yearly" ? Qt.alpha(theme.accent, 0.22)
                                   : sideYearlyBtn.hovered ? ui.hover : ui.raised
                            border.color: backend.frontSection === "yearly" ? theme.accent : ui.border
                        }
                        contentItem: Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "list"
                                size: 13
                                color: backend.frontSection === "yearly" ? theme.accent : ui.textMuted
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("Yearly")
                                color: backend.frontSection === "yearly" ? ui.text : ui.textBody
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    AbstractButton {
                        id: sideHabitsBtn
                        Layout.fillWidth: true
                        implicitHeight: 32
                        hoverEnabled: true
                        onClicked: {
                            win.trackerSingleSlot = 0
                            backend.openFrontSection("habits", backend.habitSpread)
                        }
                        background: Rectangle {
                            radius: ui.radiusSm
                            color: backend.frontSection === "habits" ? Qt.alpha(theme.accent, 0.22)
                                   : sideHabitsBtn.hovered ? ui.hover : ui.raised
                            border.color: backend.frontSection === "habits" ? theme.accent : ui.border
                        }
                        contentItem: Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "grid"
                                size: 13
                                color: backend.frontSection === "habits" ? theme.accent : ui.textMuted
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTr("Habits")
                                color: backend.frontSection === "habits" ? ui.text : ui.textBody
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                // ── Day checklist ──────────────────────────────────────
                Rule { visible: side.dayVisible }
                SectionTitle {
                    id: todoTitle
                    visible: side.dayVisible
                    text: qsTr("Tasks of the day")
                    // Tasks moved on to tomorrow no longer count here.
                    readonly property var counts: {
                        let done = 0, open = 0
                        for (let i = 0; i < backend.todos.length; ++i) {
                            const todo = backend.todos[i]
                            if (todo.moved)
                                continue
                            if (todo.done)
                                ++done
                            else
                                ++open
                        }
                        return { done: done, open: open, total: done + open }
                    }
                    trailing: counts.total > 0 ? counts.done + " / " + counts.total : ""
                }

                Repeater {
                    model: side.dayVisible ? backend.todos : []
                    delegate: Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(30, todoText.implicitHeight + 10)
                        HoverHandler { id: todoHover }

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: -8
                            anchors.rightMargin: -8
                            radius: ui.radiusSm
                            color: todoHover.hovered ? ui.hover : "transparent"
                        }

                        AbstractButton {
                            id: check
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            enabled: !(modelData.moved === true)
                            onClicked: backend.toggleTodo(index)
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: modelData.text
                            Accessible.checked: modelData.done
                            background: Rectangle {
                                radius: 5
                                color: modelData.done ? theme.accent : "transparent"
                                border.color: modelData.done ? theme.accent
                                            : (modelData.moved === true) ? "transparent" : ui.borderStrong
                                border.width: 1.5
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }
                            // Done gets a tick; moved on gets an arrow, as in
                            // a bullet journal.
                            contentItem: Icon {
                                visible: modelData.done || (modelData.moved === true)
                                name: (modelData.moved === true) ? "chevron-right" : "check"
                                size: (modelData.moved === true) ? 16 : 12
                                stroke: (modelData.moved === true) ? 2.2 : 3
                                color: (modelData.moved === true) ? ui.textMuted : theme.accentForeground
                            }
                        }
                        Text {
                            id: todoText
                            anchors.left: check.right
                            anchors.leftMargin: 10
                            anchors.right: removeTodo.left
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: (modelData.moved === true) ? modelData.text + "  ·  " + qsTr("moved to tomorrow")
                                                  : modelData.text
                            color: modelData.done || (modelData.moved === true) ? ui.textMuted : ui.textBody
                            font.pixelSize: 13
                            font.strikeout: modelData.done
                            wrapMode: Text.Wrap
                            MouseArea {
                                anchors.fill: parent
                                enabled: !(modelData.moved === true)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: backend.toggleTodo(index)
                            }
                        }
                        IconButton {
                            id: removeTodo
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: 24
                            implicitHeight: 24
                            iconName: "x"
                            iconSize: 12
                            tint: ui.textMuted
                            danger: true
                            opacity: todoHover.hovered ? 1 : 0
                            tip: qsTr("Delete task")
                            onClicked: backend.removeTodo(index)
                        }
                    }
                }

                // Quick add: type and press Enter.
                Item {
                    visible: side.dayVisible
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    Icon {
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        name: "plus"
                        size: 14
                        color: todoInput.activeFocus ? theme.accent : ui.textMuted
                    }
                    TextInput {
                        id: todoInput
                        objectName: "todoInput"
                        anchors.left: parent.left
                        anchors.leftMargin: 28
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        color: ui.text
                        font.pixelSize: 13
                        clip: true
                        selectByMouse: true
                        selectionColor: theme.accent
                        selectedTextColor: theme.accentForeground
                        maximumLength: 200
                        onAccepted: {
                            if (backend.addTodo(text))
                                text = ""
                        }
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: todoInput.text.length === 0
                            text: qsTr("Add a task")
                            color: ui.textMuted
                            font.pixelSize: 13
                        }
                    }
                    Rectangle {
                        anchors.left: todoInput.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: todoInput.activeFocus ? theme.accent : "transparent"
                    }
                }

                // Unfinished tasks go on to the next day in one move.
                AbstractButton {
                    id: carryButton
                    objectName: "carryOver"
                    visible: side.dayVisible && todoTitle.counts.open > 0
                             && backend.date !== backend.coverYear + "-12-31"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    hoverEnabled: true
                    onClicked: backend.carryOverTodos()
                    background: Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: -8
                        anchors.rightMargin: -8
                        radius: ui.radiusSm
                        color: carryButton.hovered ? ui.hover : "transparent"
                    }
                    contentItem: Row {
                        spacing: 10
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron-right"
                            size: 16
                            color: carryButton.hovered ? ui.text : ui.textMuted
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Move unfinished to tomorrow (%n)", "", todoTitle.counts.open)
                            color: carryButton.hovered ? ui.text : ui.textMuted
                            font.pixelSize: 13
                        }
                    }
                }

                // ── Labels ─────────────────────────────────────────────
                Rule { visible: side.dayVisible }
                SectionTitle {
                    visible: side.dayVisible
                    text: qsTr("Labels")
                }
                Flow {
                    visible: side.dayVisible
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 6
                    Repeater {
                        model: win.labelDefs
                        delegate: AbstractButton {
                            id: labelChip
                            readonly property bool on: backend.labels.indexOf(modelData.id) >= 0
                            height: 28
                            width: labelRow.implicitWidth + 22
                            hoverEnabled: true
                            onClicked: backend.toggleLabel(modelData.id)
                            Accessible.role: Accessible.CheckBox
                            Accessible.name: modelData.name
                            Accessible.checked: on
                            background: Rectangle {
                                radius: 14
                                color: labelChip.on ? Qt.alpha(modelData.color, 0.16)
                                     : labelChip.hovered ? ui.hover : "transparent"
                                border.color: labelChip.on ? Qt.alpha(modelData.color, 0.55) : ui.border
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }
                            contentItem: Item {
                                Row {
                                    id: labelRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 7
                                        height: 7
                                        radius: 3.5
                                        color: modelData.color
                                    }
                                    Text {
                                        text: modelData.name
                                        color: labelChip.on ? ui.text : ui.textMuted
                                        font.pixelSize: 12
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Upcoming reminders ─────────────────────────────────
                Rule {}
                SectionTitle {
                    id: upcomingTitle
                    text: qsTr("Upcoming reminders")
                    readonly property var upcoming: {
                        const list = []
                        for (let i = 0; i < backend.reminders.length; ++i)
                            if (!backend.reminders[i].fired)
                                list.push(backend.reminders[i])
                        list.sort(function(a, b) { return a.when < b.when ? -1 : 1 })
                        return list.slice(0, 3)
                    }
                }
                Repeater {
                    model: upcomingTitle.upcoming
                    delegate: ColumnLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 4
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: modelData.title
                            color: ui.textBody
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                        Text {
                            text: modelData.time
                            color: ui.textMuted
                            font.pixelSize: 11
                            font.features: { "tnum": 1 }
                        }
                    }
                }
                AbstractButton {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    hoverEnabled: true
                    onClicked: reminderDrawer.open()
                    background: Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: -8
                        anchors.rightMargin: -8
                        radius: ui.radiusSm
                        color: parent.hovered ? ui.hover : "transparent"
                    }
                    contentItem: RowLayout {
                        spacing: 10
                        Icon { Layout.leftMargin: 2; name: "plus"; size: 14; color: ui.textMuted }
                        Text {
                            Layout.fillWidth: true
                            text: upcomingTitle.upcoming.length === 0 ? qsTr("Nothing coming up. Add a reminder")
                                                                      : qsTr("Add a reminder")
                            color: ui.textMuted
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
