import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Year-in-pixels Habit Tracker spread:
// Left page (pageSlot 0): January – June (6 months × 31 days) + multi-habit colour selector
// Right page (pageSlot 1): July – December (6 months × 31 days) + active habit indicator & new spread "+"
// Users can add multiple habits, pick a distinct colour for each habit, and paint cells
// across both pages in the active habit's colour (multiple habits on the same day split the cell cleanly).
Item {
    id: root
    objectName: "habitTrackerPage"

    // 0 = left half (Jan–Jun), 1 = right half (Jul–Dec) of the active habit spread.
    property int pageSlot: 0
    readonly property int activeYear: Number(backend.coverYear) || 2026
    readonly property int sheetIndex: Math.max(0, Math.min(backend.habitSpread, backend.habitSheets.length - 1))
    readonly property bool hasSheet: backend.habitSheets.length > 0
    readonly property var sheet: hasSheet ? backend.habitSheets[sheetIndex] : null
    readonly property var habits: sheet && sheet.habits ? sheet.habits : []
    readonly property int safeHabitIndex: habits.length > 0 ? Math.max(0, Math.min(win.activeHabitIndex, habits.length - 1)) : 0
    readonly property var activeHabit: habits.length > 0 ? habits[safeHabitIndex] : ({ name: "", color: "#e58a9e" })
    readonly property var marks: sheet && sheet.marks ? sheet.marks : ({})
    readonly property string activeColor: activeHabit.color || "#e58a9e"
    readonly property int startMonth: pageSlot === 0 ? 1 : 7

    readonly property var swatchPalette: [
        "#e58a9e", "#ebd057", "#84c99b", "#7ab3e6", "#b89ae8",
        "#f0a476", "#d9786c", "#76c7c0", "#c8a96e", "#9fa8da"
    ]
    readonly property var monthShort: [
        qsTr("Jan"), qsTr("Feb"), qsTr("Mar"), qsTr("Apr"), qsTr("May"), qsTr("Jun"),
        qsTr("Jul"), qsTr("Aug"), qsTr("Sep"), qsTr("Oct"), qsTr("Nov"), qsTr("Dec")
    ]
    readonly property var monthNames: [
        qsTr("January"), qsTr("February"), qsTr("March"), qsTr("April"),
        qsTr("May"), qsTr("June"), qsTr("July"), qsTr("August"),
        qsTr("September"), qsTr("October"), qsTr("November"), qsTr("December")
    ]
    readonly property var weekdayShort: [
        qsTr("W1"), qsTr("W2"), qsTr("W3"), qsTr("W4"), qsTr("W5"), qsTr("W6"), qsTr("W7")
    ]
    readonly property var weekdayNames: [
        qsTr("Monday"), qsTr("Tuesday"), qsTr("Wednesday"), qsTr("Thursday"),
        qsTr("Friday"), qsTr("Saturday"), qsTr("Sunday")
    ]

    function colorsForKey(key) {
        if (!marks || !marks[key])
            return []
        const val = marks[key]
        if (typeof val === "string") {
            if (val.indexOf(",") >= 0) {
                const parts = val.split(",")
                const out = []
                for (let i = 0; i < parts.length; ++i) {
                    const s = parts[i].trim()
                    if (s.length > 0)
                        out.push(s)
                }
                return out
            }
            return val.length > 0 ? [val] : []
        }
        if (val && typeof val.length === "number") {
            const out = []
            for (let i = 0; i < val.length; ++i) {
                const s = String(val[i]).trim()
                if (s.length > 0)
                    out.push(s)
            }
            return out
        }
        return []
    }

    function hasColorOnKey(key, col) {
        const list = colorsForKey(key)
        const target = (col || "").toLowerCase()
        for (let i = 0; i < list.length; ++i)
            if (String(list[i]).toLowerCase() === target)
                return true
        return false
    }

    function countMarksForColor(col) {
        if (!marks || !col)
            return 0
        let n = 0
        const target = col.toLowerCase()
        for (let k in marks) {
            const list = colorsForKey(k)
            for (let i = 0; i < list.length; ++i) {
                if (String(list[i]).toLowerCase() === target) {
                    ++n
                    break
                }
            }
        }
        return n
    }

    function nextUnusedColor() {
        for (let i = 0; i < swatchPalette.length; ++i) {
            const c = swatchPalette[i].toLowerCase()
            let used = false
            for (let j = 0; j < habits.length; ++j) {
                if ((habits[j].color || "").toLowerCase() === c) {
                    used = true
                    break
                }
            }
            if (!used)
                return swatchPalette[i]
        }
        return swatchPalette[habits.length % swatchPalette.length]
    }

    function habitNamesForKey(key) {
        const cols = colorsForKey(key)
        if (cols.length === 0)
            return ""
        const names = []
        for (let i = 0; i < cols.length; ++i) {
            const c = String(cols[i]).toLowerCase()
            for (let j = 0; j < habits.length; ++j) {
                if ((habits[j].color || "").toLowerCase() === c && habits[j].name) {
                    names.push(habits[j].name)
                    break
                }
            }
        }
        return names.join(", ")
    }

    onSheetIndexChanged: {
        if (win.activeHabitIndex >= habits.length)
            win.activeHabitIndex = 0
        gridCanvas.requestPaint()
    }
    onPageSlotChanged: gridCanvas.requestPaint()
    onActiveYearChanged: gridCanvas.requestPaint()

    Connections {
        target: backend
        function onTrackersChanged() {
            if (win.activeHabitIndex >= habits.length)
                win.activeHabitIndex = Math.max(0, habits.length - 1)
            gridCanvas.requestPaint()
        }
        function onCoverChanged() { gridCanvas.requestPaint() }
    }
    Connections {
        target: win
        function onDarkPageChanged() { gridCanvas.requestPaint() }
        function onActiveHabitIndexChanged() { gridCanvas.requestPaint() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 14
        anchors.bottomMargin: 12
        spacing: 8
        visible: root.hasSheet

        // ── Top header (identical fixed height on left & right pages so rows 1..31 line up!) ──
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 84

            // Left page header: Title + colour palette for active habit + horizontal multi-habit chips
            ColumnLayout {
                anchors.fill: parent
                visible: root.pageSlot === 0
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: qsTr("Habit Tracker")
                        color: win.ink
                        font.family: ui.display
                        font.pixelSize: 21
                        font.weight: Font.Bold
                    }

                    Item { Layout.fillWidth: true }

                    // Pick colour for the currently selected habit in 1 click
                    Row {
                        spacing: 4
                        Repeater {
                            model: root.swatchPalette
                            delegate: Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 13
                                height: 13
                                radius: 6.5
                                color: modelData
                                border.color: root.activeColor.toLowerCase() === modelData.toLowerCase()
                                              ? win.ink : Qt.alpha(win.inkSoft, 0.35)
                                border.width: root.activeColor.toLowerCase() === modelData.toLowerCase() ? 1.8 : 1
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: backend.updateHabitLegend(
                                        root.sheetIndex,
                                        root.safeHabitIndex,
                                        root.activeHabit.name || "",
                                        modelData)
                                    ToolTip.visible: containsMouse
                                    ToolTip.delay: 400
                                    ToolTip.text: qsTr("Colour")
                                }
                            }
                        }
                    }
                }

                // Multi-habit chips strip: click any habit to paint in its colour, edit name inline, or "+" to add another!
                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    contentWidth: chipsRow.implicitWidth
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: chipsRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: root.habits
                            delegate: Rectangle {
                                id: chip
                                readonly property bool isActive: index === root.safeHabitIndex
                                readonly property string itemColor: modelData.color || "#e58a9e"
                                readonly property int count: root.countMarksForColor(itemColor)
                                height: 30
                                width: chipInner.implicitWidth + 16
                                radius: 15
                                color: isActive ? Qt.alpha(itemColor, win.darkPage ? 0.28 : 0.22) : "transparent"
                                border.color: isActive ? itemColor : win.rule
                                border.width: isActive ? 1.8 : 1

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.activeHabitIndex = index
                                }

                                Row {
                                    id: chipInner
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 12
                                        height: 12
                                        radius: 6
                                        color: chip.itemColor
                                        border.color: Qt.darker(chip.itemColor, 1.2)
                                        border.width: 1
                                    }

                                    TextInput {
                                        id: chipName
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(66, Math.min(130, contentWidth + 8))
                                        text: modelData.name || ""
                                        color: win.ink
                                        selectionColor: theme.accent
                                        selectedTextColor: theme.accentForeground
                                        font.family: win.textFont
                                        font.pixelSize: 12
                                        font.weight: chip.isActive ? Font.DemiBold : Font.Normal
                                        selectByMouse: true
                                        clip: true
                                        onActiveFocusChanged: if (activeFocus) win.activeHabitIndex = index
                                        onTextEdited: backend.updateHabitLegend(root.sheetIndex, index, text, chip.itemColor)
                                        Connections {
                                            target: backend
                                            function onTrackersChanged() {
                                                const fresh = modelData.name || ""
                                                if (!chipName.activeFocus && chipName.text !== fresh)
                                                    chipName.text = fresh
                                            }
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            visible: chipName.text.length === 0 && !chipName.activeFocus
                                            text: qsTr("Habit name...")
                                            color: Qt.alpha(win.inkSoft, 0.72)
                                            font: chipName.font
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: chip.count > 0
                                        text: String(chip.count)
                                        color: win.inkSoft
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                    }

                                    IconButton {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: root.habits.length > 1
                                        implicitWidth: 16
                                        implicitHeight: 16
                                        iconName: "x"
                                        iconSize: 9
                                        tint: win.inkSoft
                                        danger: true
                                        tip: qsTr("Delete")
                                        onClicked: backend.removeHabitLegend(root.sheetIndex, index)
                                    }
                                }
                            }
                        }

                        // "+ Add habit" button right inside the strip
                        AbstractButton {
                            id: addHabitChipBtn
                            visible: root.habits.length < 10
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: addHabitChipRow.implicitWidth + 16
                            implicitHeight: 28
                            hoverEnabled: true
                            onClicked: {
                                const nextCol = root.nextUnusedColor()
                                backend.addHabitLegend(root.sheetIndex, "", nextCol)
                                win.activeHabitIndex = root.habits.length - 1
                            }
                            background: Rectangle {
                                radius: 14
                                color: addHabitChipBtn.hovered ? Qt.alpha(win.ink, 0.08) : "transparent"
                                border.color: win.rule
                            }
                            contentItem: Row {
                                id: addHabitChipRow
                                anchors.centerIn: parent
                                spacing: 4
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "plus"
                                    size: 11
                                    color: win.inkSoft
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: qsTr("Add habit")
                                    color: win.inkSoft
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                }
                            }
                        }
                    }
                }
            }

            // Right page header: Year + active brush pill + quiet "+" (new spread) & delete extra spread
            ColumnLayout {
                anchors.fill: parent
                visible: root.pageSlot === 1
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: backend.coverYear
                        color: win.ink
                        font.family: ui.display
                        font.pixelSize: 21
                        font.weight: Font.Bold
                    }

                    Item { Layout.fillWidth: true }

                    IconButton {
                        implicitWidth: 26
                        implicitHeight: 26
                        iconName: "plus"
                        iconSize: 13
                        tint: win.inkSoft
                        tip: qsTr("New habit page")
                        onClicked: {
                            win.activeHabitIndex = 0
                            backend.addHabitSheet()
                        }
                    }
                    IconButton {
                        visible: root.sheetIndex >= 1
                        implicitWidth: 26
                        implicitHeight: 26
                        iconName: "trash"
                        iconSize: 13
                        tint: win.inkSoft
                        danger: true
                        tip: qsTr("Remove page")
                        onClicked: {
                            win.activeHabitIndex = 0
                            backend.removeHabitSheet(root.sheetIndex)
                        }
                    }
                }

                // Active painting habit indicator so you always know which colour you are painting with on Jul–Dec too
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 12
                        Layout.preferredHeight: 12
                        radius: 6
                        color: root.activeColor
                        border.color: Qt.darker(root.activeColor, 1.2)
                        border.width: 1
                    }

                    Text {
                        Layout.fillWidth: true
                        readonly property int cnt: root.countMarksForColor(root.activeColor)
                        readonly property string hName: root.activeHabit.name && root.activeHabit.name.length > 0
                                                        ? root.activeHabit.name
                                                        : qsTr("Success is the product of daily habits.")
                        text: cnt > 0 ? hName + "  ·  " + qsTr("%1 days").arg(cnt) : hName
                        color: win.inkSoft
                        font.family: ui.serif
                        font.italic: !(root.activeHabit.name && root.activeHabit.name.length > 0)
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: win.rule
        }

        // ── Full-page 6-Month × 31-Day Interactive Grid ────────────────
        Item {
            id: gridHost
            Layout.fillWidth: true
            Layout.fillHeight: true

            Canvas {
                id: gridCanvas
                anchors.fill: parent
                antialiasing: true

                property int hoverMonth: 0
                property int hoverDay: 0

                function metrics() {
                    const leftPad = 26
                    const topPad = 24
                    const rightPad = 6
                    const botPad = 4
                    const availW = Math.max(120, width - leftPad - rightPad)
                    const availH = Math.max(180, height - topPad - botPad)
                    const colW = availW / 6
                    const rowH = availH / 31
                    const boxH = Math.max(9, rowH - 3.0)
                    const boxW = Math.min(colW - 10, boxH * 1.45)
                    return {
                        leftPad: leftPad,
                        topPad: topPad,
                        colW: colW,
                        rowH: rowH,
                        boxW: boxW,
                        boxH: boxH
                    }
                }

                function hitTest(px, py) {
                    const m = metrics()
                    const col = Math.floor((px - m.leftPad) / m.colW)
                    const row = Math.floor((py - m.topPad) / m.rowH)
                    if (col < 0 || col >= 6 || row < 0 || row >= 31)
                        return { month: 0, day: 0 }
                    const month = root.startMonth + col
                    const day = row + 1
                    if (day > backend.daysInYearMonth(root.activeYear, month))
                        return { month: 0, day: 0 }
                    return { month: month, day: day }
                }

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    if (!root.hasSheet)
                        return

                    const m = metrics()
                    const inkCol = String(win.ink)
                    const softCol = String(win.inkSoft)
                    const isDark = win.darkPage

                    // 6 crisp month column headers (Oca..Haz on left, Tem..Ara on right)
                    ctx.fillStyle = inkCol
                    ctx.font = "600 12px \"Noto Serif\""
                    ctx.textAlign = "center"
                    ctx.textBaseline = "middle"
                    for (let c = 0; c < 6; ++c) {
                        const mo = root.startMonth + c
                        const cx = m.leftPad + c * m.colW + m.colW / 2
                        ctx.fillText(root.monthShort[mo - 1], cx, m.topPad - 12)
                    }

                    // Subtle column guide hairlines
                    ctx.strokeStyle = isDark ? "rgba(236,230,218,0.06)" : "rgba(95,84,70,0.07)"
                    ctx.lineWidth = 1
                    for (let c = 1; c < 6; ++c) {
                        const gx = m.leftPad + c * m.colW
                        ctx.beginPath()
                        ctx.moveTo(gx, m.topPad - 4)
                        ctx.lineTo(gx, m.topPad + m.rowH * 31)
                        ctx.stroke()
                    }

                    // Day numbers 1..31 down the left margin
                    ctx.fillStyle = softCol
                    ctx.font = "500 " + Math.max(9, Math.min(11, Math.floor(m.boxH * 0.72))) + "px \"Noto Sans\""
                    ctx.textAlign = "right"
                    ctx.textBaseline = "middle"
                    for (let d = 1; d <= 31; ++d) {
                        const cy = m.topPad + (d - 1) * m.rowH + m.rowH / 2
                        ctx.fillText(String(d), m.leftPad - 7, cy)
                    }

                    // 6 × 31 roomy rounded cells:
                    // - 0 marks: clean undivided box
                    // - 1 mark: 100% solid fill in that habit's colour
                    // - 2+ marks: split cleanly into equal opaque bands ONLY for the colours added to that day
                    const rad = Math.min(4, m.boxH * 0.25)
                    const wdFontPx = Math.max(7, Math.min(9, Math.floor(m.boxH * 0.56)))
                    const habitList = root.habits
                    for (let c = 0; c < 6; ++c) {
                        const mo = root.startMonth + c
                        const maxD = backend.daysInYearMonth(root.activeYear, mo)
                        const mm = mo < 10 ? "0" + mo : String(mo)
                        const cx = m.leftPad + c * m.colW + (m.colW - m.boxW) / 2
                        for (let d = 1; d <= 31; ++d) {
                            const cy = m.topPad + (d - 1) * m.rowH + (m.rowH - m.boxH) / 2
                            if (d > maxD)
                                continue
                            const dd = d < 10 ? "0" + d : String(d)
                            const key = mm + "-" + dd
                            const wd = backend.weekdayOfDate(root.activeYear, mo, d)
                            const isWeekend = wd >= 6

                            // Collect ONLY the colours actually marked on this day (in habit list order)
                            const dayCols = []
                            for (let hi = 0; hi < habitList.length; ++hi) {
                                const hCol = habitList[hi].color || "#e58a9e"
                                if (root.hasColorOnKey(key, hCol))
                                    dayCols.push(hCol)
                            }
                            // Preserve any legacy marked colours not currently in habitList
                            const rawCols = root.colorsForKey(key)
                            for (let ri = 0; ri < rawCols.length; ++ri) {
                                const rc = String(rawCols[ri])
                                let seen = false
                                for (let di = 0; di < dayCols.length; ++di) {
                                    if (dayCols[di].toLowerCase() === rc.toLowerCase()) {
                                        seen = true
                                        break
                                    }
                                }
                                if (!seen)
                                    dayCols.push(rc)
                            }

                            if (dayCols.length > 0) {
                                ctx.save()
                                ctx.beginPath()
                                ctx.roundedRect(cx, cy, m.boxW, m.boxH, rad, rad)
                                ctx.clip()
                                ctx.globalAlpha = 1.0
                                for (let bi = 0; bi < dayCols.length; ++bi) {
                                    const sx0 = cx + Math.round((bi * m.boxW) / dayCols.length)
                                    const sx1 = cx + Math.round(((bi + 1) * m.boxW) / dayCols.length)
                                    ctx.fillStyle = dayCols[bi]
                                    ctx.fillRect(sx0, cy, Math.max(1, sx1 - sx0), m.boxH)
                                }
                                ctx.restore()

                                ctx.beginPath()
                                ctx.roundedRect(cx, cy, m.boxW, m.boxH, rad, rad)
                                ctx.strokeStyle = dayCols.length === 1
                                    ? Qt.darker(dayCols[0], 1.15)
                                    : (isDark ? "rgba(236,230,218,0.38)" : "rgba(47,42,35,0.32)")
                                ctx.lineWidth = 1.05
                                ctx.stroke()
                            } else {
                                ctx.beginPath()
                                ctx.roundedRect(cx, cy, m.boxW, m.boxH, rad, rad)
                                if (isWeekend) {
                                    ctx.fillStyle = isDark ? "rgba(210,168,102,0.11)" : "rgba(86,27,42,0.065)"
                                    ctx.fill()
                                }
                                ctx.strokeStyle = isWeekend
                                    ? (isDark ? "rgba(210,168,102,0.34)" : "rgba(86,27,42,0.34)")
                                    : (isDark ? "rgba(236,230,218,0.22)" : "rgba(95,84,70,0.30)")
                                ctx.lineWidth = 1.0
                                ctx.stroke()
                            }

                            // Subtle weekday label inside each box
                            if (m.boxW >= 20 && m.boxH >= 11) {
                                ctx.fillStyle = dayCols.length > 0
                                    ? (isDark ? "rgba(20,20,22,0.72)" : "rgba(47,42,35,0.68)")
                                    : (isWeekend ? (isDark ? "rgba(210,168,102,0.75)" : "rgba(86,27,42,0.58)")
                                                 : (isDark ? "rgba(236,230,218,0.30)" : "rgba(95,84,70,0.36)"))
                                ctx.font = (isWeekend ? "600 " : "400 ") + wdFontPx + "px \"Noto Sans\""
                                ctx.textAlign = "center"
                                ctx.textBaseline = "middle"
                                ctx.fillText(root.weekdayShort[wd - 1], cx + m.boxW / 2, cy + m.boxH / 2 + 0.5)
                            }

                            if (hoverMonth === mo && hoverDay === d) {
                                ctx.beginPath()
                                ctx.roundedRect(cx - 1.5, cy - 1.5, m.boxW + 3, m.boxH + 3, rad + 1, rad + 1)
                                ctx.strokeStyle = inkCol
                                ctx.lineWidth = 1.5
                                ctx.stroke()
                            }
                        }
                    }
                }

                MouseArea {
                    id: gridMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: gridCanvas.hoverMonth > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

                    property string lastDragKey: ""
                    property bool dragErase: false

                    function applyAt(mx, my, isInitialClick) {
                        const hit = gridCanvas.hitTest(mx, my)
                        if (hit.month === 0)
                            return
                        const key = hit.month + "-" + hit.day
                        if (!isInitialClick && key === lastDragKey)
                            return
                        lastDragKey = key

                        const mm = hit.month < 10 ? "0" + hit.month : String(hit.month)
                        const dd = hit.day < 10 ? "0" + hit.day : String(hit.day)
                        const hasActive = root.hasColorOnKey(mm + "-" + dd, root.activeColor)

                        if (isInitialClick) {
                            dragErase = hasActive
                            backend.toggleHabitMark(root.sheetIndex, hit.month, hit.day, root.activeColor)
                        } else {
                            if (dragErase && hasActive)
                                backend.toggleHabitMark(root.sheetIndex, hit.month, hit.day, root.activeColor)
                            else if (!dragErase && !hasActive)
                                backend.toggleHabitMark(root.sheetIndex, hit.month, hit.day, root.activeColor)
                        }
                    }

                    onPressed: function(mouse) {
                        lastDragKey = ""
                        applyAt(mouse.x, mouse.y, true)
                    }
                    onPositionChanged: function(mouse) {
                        const hit = gridCanvas.hitTest(mouse.x, mouse.y)
                        if (hit.month !== gridCanvas.hoverMonth || hit.day !== gridCanvas.hoverDay) {
                            gridCanvas.hoverMonth = hit.month
                            gridCanvas.hoverDay = hit.day
                            gridCanvas.requestPaint()
                        }
                        if (pressed)
                            applyAt(mouse.x, mouse.y, false)
                    }
                    onExited: {
                        if (gridCanvas.hoverMonth !== 0) {
                            gridCanvas.hoverMonth = 0
                            gridCanvas.hoverDay = 0
                            gridCanvas.requestPaint()
                        }
                    }
                    ToolTip.visible: containsMouse && gridCanvas.hoverMonth > 0
                    ToolTip.delay: 300
                    ToolTip.text: {
                        if (gridCanvas.hoverMonth <= 0)
                            return ""
                        const mm = gridCanvas.hoverMonth < 10 ? "0" + gridCanvas.hoverMonth : String(gridCanvas.hoverMonth)
                        const dd = gridCanvas.hoverDay < 10 ? "0" + gridCanvas.hoverDay : String(gridCanvas.hoverDay)
                        const base = gridCanvas.hoverDay + " " + root.monthNames[gridCanvas.hoverMonth - 1]
                                     + " " + root.activeYear + " · "
                                     + root.weekdayNames[backend.weekdayOfDate(root.activeYear, gridCanvas.hoverMonth, gridCanvas.hoverDay) - 1]
                        const marked = root.habitNamesForKey(mm + "-" + dd)
                        return marked ? base + "\n" + marked : base
                    }
                }
            }
        }
    }
}
