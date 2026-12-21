import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtCore
import QtQuick.Dialogs

ApplicationWindow {
    id: win
    width: 1320
    height: 840
    minimumWidth: 340
    minimumHeight: 520
    visible: true
    title: "Ajandist"
    color: ui.bg
    font.family: ui.font

    Material.theme: Material.Dark
    Material.accent: theme.accent
    Material.background: ui.surface
    Material.foreground: ui.text

    // Interface tokens: one calm dark frame around the paper. Only the
    // Omarchy accent is borrowed from the desktop theme.
    // Interface tokens follow noir-components' "night" palette: a quiet
    // frame around the paper. The accent is Omarchy's, or Ajandist's gold foil.
    QtObject {
        id: ui
        readonly property color bg: "#1a1b26"
        readonly property color sunk: "#13141c"
        readonly property color surface: "#1f2130"
        readonly property color raised: "#24283b"
        readonly property color overlay: "#24283b"
        readonly property color border: "#2c3048"
        readonly property color borderStrong: "#414868"
        readonly property color text: "#c0caf5"
        readonly property color textBody: "#a9b1d6"
        readonly property color textMuted: "#7f88b3"
        readonly property color textFaint: "#565f89"
        readonly property color hover: Qt.rgba(0.75, 0.79, 0.96, 0.07)
        readonly property color pressed: Qt.rgba(0.75, 0.79, 0.96, 0.12)
        readonly property color danger: "#f7768e"
        readonly property color cloth: "#561b2a"
        readonly property color foil: "#d2a866"
        readonly property int radiusSm: 8
        readonly property int radius: 11
        readonly property int radiusLg: 16
        readonly property string font: "Noto Sans"
        readonly property string serif: "Noto Serif, Liberation Serif"
        readonly property string display: "Playfair Display"
        readonly property string emoji: "Noto Color Emoji"
    }

    // Interface choices survive a restart; pages keep their own settings.
    Settings {
        id: prefs
        location: StandardPaths.writableLocation(StandardPaths.AppConfigLocation) + "/ui.ini"
        property alias darkPage: win.darkPage
        property alias sidebarOpen: win.sidebarOpen
        property alias monthIntroOnFirst: win.monthIntroEnabled
        property alias pageTurnEnabled: win.pageTurnEnabled
        property bool sound: true
    }

    property bool darkPage: false
    property bool sidebarOpen: true
    property bool monthIntroEnabled: true
    property bool pendingMonthIntro: false
    property bool suppressMonthIntro: false
    property bool enteredDailyFromHabits: false
    property bool pageTurnEnabled: true
    readonly property bool turning: pageTurn.busy
    readonly property bool inFrontSection: !backend.coverMode && backend.frontSection !== ""
    property string yearlyBrushColor: "#e8d5b7"
    readonly property var yearlyBrushColors: ["#e8d5b7", "#f2b8c6", "#f3e48c", "#c5e3b0", "#bdd8f2", "#d9c4ef"]
    property int activeHabitIndex: 0
    property int trackerSingleSlot: 0

    // Turning by hand from a page edge works on daily AND front-matter pages.
    function startPull(delta) {
        if (!pageTurnEnabled || backend.coverMode || monthIntro.shown)
            return false
        return pageTurn.beginDrag(delta)
    }
    function pullTo(amount) { pageTurn.dragTo(amount) }
    function releasePull(commit) { pageTurn.endDrag(commit) }

    function maxHabitSpread() {
        return Math.max(0, backend.habitSheets.length - 1)
    }
    function maxYearlySpread() {
        return Math.max(0, Math.floor((4 + backend.yearlyExtraPages.length - 1) / 2))
    }

    // Moves one physical page/spread through the book and returns true when
    // the view actually changed (used by PageTurn's 3D curl animation).
    // Order: Cover -> Yearly Log -> Habit Tracker -> Daily Pages.
    function stepBook(delta) {
        if (backend.coverMode) {
            if (delta > 0) {
                backend.openFrontSection("yearly", 0)
                return true
            }
            return false
        }
        if (backend.frontSection === "yearly") {
            const maxS = maxYearlySpread()
            const totalPages = 4 + backend.yearlyExtraPages.length
            if (!win.spread) {
                if (delta > 0 && win.trackerSingleSlot === 0
                    && backend.yearlySpread * 2 + 1 < totalPages) {
                    win.trackerSingleSlot = 1
                    backend.playPageSound()
                    return true
                }
                if (delta < 0 && win.trackerSingleSlot === 1) {
                    win.trackerSingleSlot = 0
                    backend.playPageSound()
                    return true
                }
            }
            if (delta < 0) {
                if (backend.yearlySpread > 0) {
                    win.trackerSingleSlot = win.spread ? 0 : 1
                    backend.setYearlySpread(backend.yearlySpread - 1)
                    return true
                }
                win.trackerSingleSlot = 0
                backend.showCover()
                return false
            }
            if (backend.yearlySpread < maxS) {
                win.trackerSingleSlot = 0
                backend.setYearlySpread(backend.yearlySpread + 1)
                return true
            }
            win.trackerSingleSlot = 0
            backend.openFrontSection("habits", 0)
            return true
        }
        if (backend.frontSection === "habits") {
            const maxS = maxHabitSpread()
            if (!win.spread) {
                if (delta > 0 && win.trackerSingleSlot === 0) {
                    win.trackerSingleSlot = 1
                    backend.playPageSound()
                    return true
                }
                if (delta < 0 && win.trackerSingleSlot === 1) {
                    win.trackerSingleSlot = 0
                    backend.playPageSound()
                    return true
                }
            }
            if (delta < 0) {
                if (backend.habitSpread > 0) {
                    win.trackerSingleSlot = win.spread ? 0 : 1
                    backend.setHabitSpread(backend.habitSpread - 1)
                    return true
                }
                win.trackerSingleSlot = win.spread ? 0 : 1
                backend.openFrontSection("yearly", maxYearlySpread())
                return true
            }
            if (backend.habitSpread < maxS) {
                win.trackerSingleSlot = 0
                backend.setHabitSpread(backend.habitSpread + 1)
                return true
            }
            win.trackerSingleSlot = 0
            win.enteredDailyFromHabits = !pageTurn.cancelling
            win.suppressMonthIntro = pageTurn.cancelling
            backend.openNotebook()
            win.suppressMonthIntro = false
            return true
        }
        if (delta < 0 && (backend.date === backend.coverYear + "-01-01"
                          || (pageTurn.cancelling && win.enteredDailyFromHabits))) {
            win.enteredDailyFromHabits = false
            win.trackerSingleSlot = win.spread ? 0 : 1
            backend.openFrontSection("habits", maxHabitSpread())
            return true
        }
        win.enteredDailyFromHabits = false
        const before = backend.date
        win.suppressMonthIntro = (delta < 0) || pageTurn.cancelling
        backend.stepDay(delta)
        win.suppressMonthIntro = false
        return backend.date !== before
    }

    // One page/day forward or back, always turned with the 3D PageTurn curl
    // across Yearly Log (Jan–Jun / Jul–Dec), Habit Tracker, and Daily Pages.
    function turnDay(delta) {
        if (monthIntro.shown) {
            monthIntro.hide()
            if (delta > 0)
                return
        }
        if (backend.coverMode) {
            if (delta > 0) {
                if (pageTurnEnabled)
                    coverPage.turnToPlanner("yearly")
                else
                    backend.openFrontSection("yearly", 0)
            }
            return
        }
        if (!pageTurnEnabled || win.drawMode)
            stepBook(delta)
        else
            pageTurn.turn(delta)
    }
    property string drawTool: "pen" // "pen", "highlighter", "shape" or "eraser"
    readonly property bool eraserMode: drawTool === "eraser"
    readonly property bool highlighterMode: drawTool === "highlighter"
    readonly property bool shapeMode: drawTool === "shape"
    property string drawShape: "triangle"
    readonly property var shapeKinds: ["triangle", "rect", "circle", "heart", "star", "arrow"]
    readonly property var shapeNames: [qsTr("Triangle"), qsTr("Square"), qsTr("Circle"),
                                       qsTr("Heart"), qsTr("Star"), qsTr("Arrow")]
    readonly property color paper: darkPage ? "#141416" : "#f7f2e8"
    readonly property color ink: darkPage ? "#ece6da" : "#2f2a23"
    readonly property color inkSoft: darkPage ? "#8f897e" : "#8b8173"
    readonly property color rule: darkPage ? "#34332f" : "#e2d8c6"
    readonly property color pageTop: darkPage ? "#18181a" : "#faf6ee"
    readonly property color pageBottom: darkPage ? "#111113" : "#f2ebdd"
    readonly property color pageBorder: darkPage ? "#2a2a2d" : "#e0d5c1"
    readonly property var pageTypes: ["agenda", "lines", "grid", "dots", "blank"]
    readonly property var pageTypeNames: [qsTr("Agenda"), qsTr("Lines"), qsTr("Grid"),
                                          qsTr("Dots"), qsTr("Blank")]
    // In the open book the agenda already has the left page, so the notes
    // page only offers the four paper patterns.
    readonly property var shapeTypes: ["lines", "grid", "dots", "blank"]
    readonly property var styleIds: ["plain", "book", "hand", "cursive", "print", "news", "typewriter", "mono"]
    readonly property var styleNames: [qsTr("Plain"), qsTr("Book"), qsTr("Handwriting"),
                                       qsTr("Cursive"), qsTr("Print"), qsTr("Newspaper"),
                                       qsTr("Typewriter"), qsTr("Mono")]
    readonly property var inkColors: ["#2f2a23", "#8a6a4a", "#c0503f", "#d0892c",
                                      "#4f7d52", "#3f6f95", "#7a5aa6"]
    readonly property var penColors: ["#000000", "#ffffff", "#6b7280", "#8a6a4a",
                                      "#c0503f", "#e05a8c", "#d9772c", "#e0b42c",
                                      "#4f7d52", "#2c9c8c", "#3f6f95", "#2a3f7d",
                                      "#7a5aa6", "#9d3b5c"]
    readonly property var quickPenColors: ["#000000", "#ffffff", "#c0503f",
                                           "#4f7d52", "#3f6f95", "#7a5aa6"]
    readonly property var highlighterColors: ["#f7e052", "#ff9ec7", "#7ee081",
                                              "#76d7ff", "#ffb366", "#d2a8ff"]

    readonly property var labelDefs: [
        { id: "important", name: qsTr("Important"), color: "#f7768e" },
        { id: "work", name: qsTr("Work"), color: "#7aa2f7" },
        { id: "personal", name: qsTr("Personal"), color: "#bb9af7" },
        { id: "health", name: qsTr("Health"), color: "#73daca" },
        { id: "family", name: qsTr("Family"), color: "#ff9e64" },
        { id: "idea", name: qsTr("Idea"), color: "#e0af68" }
    ]
    function labelColor(id) {
        for (let i = 0; i < labelDefs.length; ++i)
            if (labelDefs[i].id === id)
                return labelDefs[i].color
        return ui.textMuted
    }
    function labelName(id) {
        for (let i = 0; i < labelDefs.length; ++i)
            if (labelDefs[i].id === id)
                return labelDefs[i].name
        return id
    }

    // Every month opens with its own colour, theme and a line to carry along.
    readonly property var months: [
        { color: "#5b84b1", theme: qsTr("Beginning"),
          quote: qsTr("Waiting for the perfect moment takes a lifetime. Open the page and write the first line; the road draws itself as you walk.") },
        { color: "#c06c84", theme: qsTr("Warmth"),
          quote: qsTr("Being harsh with yourself never makes you taller. Even in the depth of winter, what keeps you going is your own warmth.") },
        { color: "#5f9e6e", theme: qsTr("Awakening"),
          quote: qsTr("Ice never melts overnight, yet spring always arrives. The quiet step you take today is the first sign of a new season.") },
        { color: "#c98bb0", theme: qsTr("Patience"),
          quote: qsTr("No quiet effort beneath the soil is ever wasted. Those who stay through the unseen days are the ones present when it blooms.") },
        { color: "#7fae4f", theme: qsTr("Momentum"),
          quote: qsTr("Inspiration rarely meets those who wait; it finds those already in motion. Start somewhere today and the wind will catch up.") },
        { color: "#d9a23f", theme: qsTr("Horizon"),
          quote: qsTr("The days have grown long, leaving more light for what matters. Set aside small doubts and chase what truly wakes you up.") },
        { color: "#d9774a", theme: qsTr("Courage"),
          quote: qsTr("If you wait for fear to vanish, you will never leave the shore. Courage is not the absence of fear, but holding the helm while your hands still shake.") },
        { color: "#c48f3b", theme: qsTr("Breath"),
          quote: qsTr("Pausing to breathe is never falling behind. No destination reached by burning yourself out is worth more than a road walked in peace.") },
        { color: "#9a7550", theme: qsTr("Clarity"),
          quote: qsTr("Do not arrive late to your own life trying to keep up with everything. Clear away the noise, and what truly matters begins to speak.") },
        { color: "#b8643c", theme: qsTr("Renewal"),
          quote: qsTr("Some endings are not losses, only room being made. Just as the season releases its dry leaves, let go of the stories you have outgrown.") },
        { color: "#7e6a9f", theme: qsTr("Depth"),
          quote: qsTr("The quietest days are when you hear yourself most clearly. Instead of counting what is missing, look closely at what you have built.") },
        { color: "#4f8090", theme: qsTr("Reflection"),
          quote: qsTr("Not everything went as planned, yet here you are — wiser and still standing. Close this year not with judgment, but with gratitude for yourself.") }
    ]
    readonly property int monthIndex: Number(backend.date.split("-")[1]) - 1
    readonly property var monthTheme: months[Math.max(0, monthIndex)]

    property bool helpVisible: false
    property bool drawMode: false
    property QtObject calendar: datePicker
    property string penColor: "#3f6f95"
    property int penWidth: 3
    property string highlighterColor: "#f7e052"
    property int highlighterWidth: 18
    property int eraserWidth: 16
    // A sticker picked from the palette waits here until the page is clicked.
    property string stickerGlyph: ""
    // Freeform text placement mode: the next click puts a text box there.
    property bool placeTextMode: false
    // The selected note, sticker or picture on the page ("" when none).
    property string selectedKind: ""
    property int selectedIndex: -1
    property Item selectedItem: null
    function selectObject(kind, index) {
        selectedKind = kind
        selectedIndex = index
    }
    function clearSelection() {
        selectedKind = ""
        selectedIndex = -1
        selectedItem = null
    }
    function removeSelected() {
        const kind = selectedKind, index = selectedIndex
        clearSelection()
        if (kind === "note") backend.removeNote(index)
        else if (kind === "image") backend.removeImage(index)
        else if (kind === "sticker") backend.removeSticker(index)
    }
    function bringNoteFront(index) {
        const top = backend.bringNoteToFront(index)
        if (top >= 0)
            selectObject("note", top)
        return top
    }
    Connections {
        target: backend
        function onDateChanged() { win.clearSelection() }
        function onCoverModeChanged() { win.clearSelection() }
        function onFrontSectionChanged() {
            win.clearSelection()
            if (backend.frontSection !== "") {
                win.startDrawing(false)
                win.stickerGlyph = ""
                win.placeTextMode = false
            }
        }
    }
    // The note TextArea currently owning the selection; used to colour only
    // the selected text instead of the whole page.
    property var activeNoteEdit: null
    property bool onBulletLine: false
    property var colorSelTarget: null
    property int colorSelStart: -1
    property int colorSelEnd: -1
    property string colorSelText: ""

    // Remembers the selection even if pressing the toolbar button collapses
    // it. getText() later proves the stored range still holds those letters.
    function rememberNoteSelection(edit, start, end, text) {
        colorSelTarget = edit
        colorSelStart = Math.min(start, end)
        colorSelEnd = Math.max(start, end)
        colorSelText = text
    }

    function clearNoteSelection() {
        colorSelTarget = null
        colorSelStart = -1
        colorSelEnd = -1
        colorSelText = ""
    }

    function captureNoteSelection() {
        const edit = activeNoteEdit
        if (edit && edit.selectedText.length > 0) {
            rememberNoteSelection(edit, edit.selectionStart, edit.selectionEnd,
                                  edit.selectedText)
            return true
        }
        if (colorSelTarget && colorSelEnd > colorSelStart
            && colorSelTarget.getText(colorSelStart, colorSelEnd) === colorSelText)
            return true
        clearNoteSelection()
        return false
    }

    // Colours just the captured selection; with no selection it changes the
    // page's default ink colour, as before.
    function applyNoteColor(color) {
        if (!captureNoteSelection()) {
            backend.setTextColor(color)
            return false
        }
        backend.setSelectionColor(colorSelTarget.textDocument,
                                  colorSelStart, colorSelEnd, color)
        if (colorSelTarget.slotIndex !== undefined)
            backend.storeSlotText(colorSelTarget.slotIndex,
                                  colorSelTarget.textDocument)
        else
            backend.storePageText(colorSelTarget.textDocument)
        return true
    }

    // Changes the font style of just the captured selection; with no selection
    // it sets the page's default writing style.
    function applyNoteStyle(style) {
        if (!captureNoteSelection()) {
            backend.setFontStyle(style)
            return false
        }
        backend.setSelectionFontStyle(colorSelTarget.textDocument,
                                      colorSelStart, colorSelEnd, style)
        if (colorSelTarget.slotIndex !== undefined)
            backend.storeSlotText(colorSelTarget.slotIndex,
                                  colorSelTarget.textDocument)
        else
            backend.storePageText(colorSelTarget.textDocument)
        return true
    }

    function toggleNotesBullet() {
        const page = spread ? rightSheet.pageItem : singleSheet.pageItem
        if (!page || !page.editor) {
            if (!spread && backend.pageType === "agenda") {
                backend.setPageType("lines")
            }
            return
        }
        const edit = page.editor
        const start = edit.selectionStart
        const end = edit.selectionEnd
        const hasSel = start !== end
        const pos = backend.toggleBulletList(edit.textDocument,
                                             hasSel ? start : edit.cursorPosition,
                                             hasSel ? end : edit.cursorPosition)
        edit.forceActiveFocus()
        if (pos >= 0)
            edit.cursorPosition = pos
        backend.storePageText(edit.textDocument)
        win.onBulletLine = backend.isBulletLine(edit.textDocument, edit.cursorPosition)
    }

    function addPhotoAuto(fileUrl) {
        startDrawing(false)
        const sheet = spread ? rightSheet : singleSheet
        const page = sheet.pageItem
        const bounds = (page && page.textBounds) ? page.textBounds()
                       : { top: 0, bottom: 0, width: sheet.width, height: sheet.height }
        if (backend.addImageAuto(fileUrl, bounds.width, bounds.height,
                                 bounds.top, bounds.bottom))
            selectObject("image", backend.images.length - 1)
    }

    function toast(text) {
        toastText.text = text
        toastBox.shown = true
        toastTimer.restart()
    }

    function isoWeek(iso) {
        const parts = iso.split("-")
        const d = new Date(Date.UTC(Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])))
        const day = d.getUTCDay() || 7
        d.setUTCDate(d.getUTCDate() + 4 - day)
        const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1))
        return Math.ceil(((d - yearStart) / 86400000 + 1) / 7)
    }

    function showMonthIntro() {
        monthIntro.show(win.monthIndex)
    }

    function isFirstOfMonth(iso) {
        return iso.length >= 10 && iso.substring(8, 10) === "01"
    }

    function maybeShowMonthIntro() {
        if (suppressMonthIntro || backend.coverMode || backend.frontSection !== "" || !monthIntroEnabled) {
            pendingMonthIntro = false
            monthIntro.hide()
            return
        }
        if (!isFirstOfMonth(backend.date)) {
            pendingMonthIntro = false
            monthIntro.hide()
            return
        }
        if (pageTurn.busy) {
            pendingMonthIntro = true
            return
        }
        pendingMonthIntro = false
        showMonthIntro()
    }

    function startDrawing(on) {
        drawMode = on
        if (on) {
            stickerGlyph = ""
            placeTextMode = false
        } else if (drawTool === "eraser") {
            drawTool = "pen"
        }
    }

    readonly property bool phone: width < 640
    readonly property bool tablet: width >= 640 && width < 1000
    readonly property bool compact: width < 900
    readonly property bool sidebarShown: sidebarOpen && width >= 1000
    // A wide and tall enough book area opens two pages: schedule left, notes right.
    readonly property bool spread: bookArea.width >= 1060 && bookArea.height >= 560
    property QtObject activeCanvas: spread ? rightSheet.canvas
                                                               : singleSheet.canvas

    // The chosen writing style follows every page, including new ones. Each
    // style uses a bundled font so it looks the same on every machine. Qt falls
    // back for missing glyphs, so a single family name is enough here.
    function fontFor(style) {
        return style === "book" ? "Noto Serif"
             : style === "hand" ? "Caveat"
             : style === "cursive" ? "Dancing Script"
             : style === "print" ? "Patrick Hand"
             : style === "news" ? "Playfair Display"
             : style === "typewriter" ? "Courier Prime"
             : style === "mono" ? "JetBrains Mono"
             : "Noto Sans"
    }
    property string textFont: fontFor(backend.fontStyle)
    property bool textItalic: false
    property int textSize: backend.fontSize
    property color textColor: backend.textColor === "" ? win.ink : backend.textColor

    // F1 and Ctrl-based keys keep the space bar and plain letters available
    // for writing, which is the whole point of a planner.
    Shortcut {
        sequences: [StandardKey.Delete, "Backspace"]
        enabled: win.selectedKind !== "" && !win.typing
        onActivated: win.removeSelected()
    }
    Shortcut { sequence: "F1"; context: Qt.ApplicationShortcut; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Ctrl+Q"; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+D"; context: Qt.ApplicationShortcut; enabled: !backend.coverMode; onActivated: win.startDrawing(!win.drawMode) }
    Shortcut { sequence: "Ctrl+L"; context: Qt.ApplicationShortcut; enabled: !win.drawMode && !backend.coverMode; onActivated: win.toggleNotesBullet() }
    Shortcut { sequence: "Ctrl+H"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: win.drawTool = win.drawTool === "highlighter" ? "pen" : "highlighter" }
    Shortcut { sequence: "Ctrl+E"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: win.drawTool = win.drawTool === "eraser" ? "pen" : "eraser" }
    // Plain arrows turn the page unless a text field has the caret; Esc
    // leaves the text so the arrows work again. PageUp/PageDown always turn.
    readonly property bool typing: activeFocusItem !== null && activeFocusItem.cursorPosition !== undefined
    Shortcut { sequence: "Left"; enabled: !win.typing; onActivated: win.turnDay(-1) }
    Shortcut { sequence: "Right"; enabled: !win.typing; onActivated: win.turnDay(1) }
    Shortcut { sequence: "PgUp"; context: Qt.ApplicationShortcut; onActivated: win.turnDay(-1) }
    Shortcut { sequence: "PgDown"; context: Qt.ApplicationShortcut; onActivated: win.turnDay(1) }
    Shortcut { sequence: "Ctrl+Left"; context: Qt.ApplicationShortcut; onActivated: win.turnDay(-1) }
    Shortcut { sequence: "Ctrl+Right"; context: Qt.ApplicationShortcut; onActivated: win.turnDay(1) }
    Shortcut { sequence: "Ctrl+T"; context: Qt.ApplicationShortcut; onActivated: backend.goToday() }
    Shortcut { sequence: "Ctrl+Home"; context: Qt.ApplicationShortcut; onActivated: backend.showCover() }
    Shortcut { sequence: "Ctrl+F"; context: Qt.ApplicationShortcut; onActivated: searchPanel.open() }
    Shortcut { sequence: "Ctrl+N"; context: Qt.ApplicationShortcut; onActivated: reminderDrawer.open() }
    Shortcut {
        sequence: "Ctrl+B"
        context: Qt.ApplicationShortcut
        onActivated: {
            if (win.width >= 1000)
                win.sidebarOpen = !win.sidebarOpen
            else if (sidebarDrawer.opened)
                sidebarDrawer.close()
            else
                sidebarDrawer.open()
        }
    }
    Shortcut { sequence: "Ctrl+G"; context: Qt.ApplicationShortcut; onActivated: datePicker.openFor(backend.date) }
    Shortcut { sequence: "Ctrl+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: activeCanvas.undo() }
    Shortcut { sequence: "Ctrl+Shift+Z"; context: Qt.ApplicationShortcut; enabled: win.drawMode && !backend.coverMode; onActivated: activeCanvas.redo() }
    Shortcut {
        sequence: "Escape"
        enabled: monthIntro.shown || win.stickerGlyph !== "" || win.placeTextMode || win.drawMode || win.typing || win.selectedKind !== ""
        onActivated: {
            if (monthIntro.shown) {
                monthIntro.hide()
            } else if (!win.typing && win.selectedKind !== "") {
                win.clearSelection()
            } else if (win.stickerGlyph !== "" || win.placeTextMode || win.drawMode) {
                win.stickerGlyph = ""
                win.placeTextMode = false
                win.startDrawing(false)
            } else {
                win.contentItem.forceActiveFocus()
            }
        }
    }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Sidebar {
                id: sidebar
                Layout.fillHeight: true
                Layout.preferredWidth: win.sidebarShown ? 292 : 0
                visible: win.sidebarShown
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // ── Top bar ────────────────────────────────────────────
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: win.phone ? 52 : 64

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: win.phone ? 8 : 14
                        anchors.rightMargin: win.phone ? 8 : 14
                        spacing: win.phone ? 2 : 4

                        IconButton {
                            objectName: "sidebarToggle"
                            iconName: "sidebar"
                            checked: win.width < 1000 && sidebarDrawer.opened
                            tip: qsTr("Sidebar") + "  (Ctrl+B)"
                            onClicked: {
                                if (win.width >= 1000)
                                    win.sidebarOpen = !win.sidebarOpen
                                else if (sidebarDrawer.opened)
                                    sidebarDrawer.close()
                                else
                                    sidebarDrawer.open()
                            }
                        }
                        Item { Layout.preferredWidth: win.phone ? 0 : 6 }

                        // Day navigation as one segmented pill (moves to bottom bar on phone).
                        Rectangle {
                            visible: !win.phone
                            Layout.preferredHeight: 36
                            Layout.preferredWidth: navRow.implicitWidth + 4
                            radius: 18
                            color: ui.raised
                            border.color: ui.border
                            Row {
                                id: navRow
                                anchors.centerIn: parent
                                spacing: 0
                                IconButton {
                                    iconName: "chevron-left"
                                    implicitHeight: 32
                                    implicitWidth: 34
                                    background: Rectangle { radius: 16; color: parent.hovered ? ui.hover : "transparent" }
                                    tip: qsTr("Previous day") + "  (Ctrl+←)"
                                    onClicked: win.turnDay(-1)
                                }
                                IconButton {
                                    label: qsTr("Today")
                                    implicitHeight: 32
                                    background: Rectangle { radius: 16; color: parent.hovered ? ui.hover : "transparent" }
                                    tip: "Ctrl+T"
                                    onClicked: backend.goToday()
                                }
                                IconButton {
                                    iconName: "chevron-right"
                                    implicitHeight: 32
                                    implicitWidth: 34
                                    background: Rectangle { radius: 16; color: parent.hovered ? ui.hover : "transparent" }
                                    tip: qsTr("Next day") + "  (Ctrl+→)"
                                    onClicked: win.turnDay(1)
                                }
                            }
                        }

                        // The date doubles as the calendar button.
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            AbstractButton {
                                id: dateButton
                                anchors.centerIn: parent
                                width: Math.min(parent.width, dateColumn.implicitWidth + 28)
                                height: 48
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                onClicked: datePicker.openFor(backend.date)
                                ToolTip.visible: hovered
                                ToolTip.delay: 600
                                ToolTip.text: qsTr("Pick a date") + "  (Ctrl+G)"
                                background: Rectangle {
                                    radius: ui.radius
                                    color: dateButton.hovered ? ui.hover : "transparent"
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                                contentItem: Column {
                                    id: dateColumn
                                    spacing: 1
                                    Row {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 8
                                        Text {
                                            text: backend.coverMode
                                                  ? qsTr("Cover") + " · " + backend.coverYear
                                                  : backend.frontSection === "habits"
                                                    ? qsTr("Habit Tracker") + " · " + backend.coverYear
                                                    : backend.frontSection === "yearly"
                                                      ? qsTr("Yearly Log") + " · " + backend.coverYear
                                                      : backend.longDate
                                            color: ui.text
                                            font.pixelSize: win.compact ? 15 : 17
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                            width: Math.min(implicitWidth, dateButton.parent.width - 60)
                                        }
                                        Icon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "chevron-down"
                                            size: 14
                                            color: ui.textMuted
                                        }
                                    }
                                    Text {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: (backend.coverMode || win.inFrontSection)
                                              ? backend.notebookName
                                              : qsTr("Week %1").arg(win.isoWeek(backend.date))
                                        color: ui.textMuted
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        IconButton {
                            iconName: "search"
                            checked: searchPanel.opened
                            tip: qsTr("Search") + "  (Ctrl+F)"
                            onClicked: searchPanel.open()
                        }
                        IconButton {
                            iconName: "list"
                            visible: !win.phone
                            checked: backend.frontSection === "yearly"
                            tip: qsTr("Yearly Log")
                            onClicked: {
                                if (backend.frontSection === "yearly")
                                    backend.openNotebook()
                                else {
                                    win.trackerSingleSlot = 0
                                    backend.openFrontSection("yearly", backend.yearlySpread)
                                }
                            }
                        }
                        IconButton {
                            iconName: "grid"
                            visible: !win.phone
                            checked: backend.frontSection === "habits"
                            tip: qsTr("Habit Tracker")
                            onClicked: {
                                if (backend.frontSection === "habits")
                                    backend.openNotebook()
                                else {
                                    win.trackerSingleSlot = 0
                                    backend.openFrontSection("habits", backend.habitSpread)
                                }
                            }
                        }
                        IconButton {
                            iconName: "book"
                            visible: !win.phone
                            checked: backend.coverMode
                            tip: qsTr("Cover page") + "  (Ctrl+Home)"
                            onClicked: backend.coverMode ? backend.openNotebook() : backend.showCover()
                        }
                        IconButton {
                            id: remindersButton
                            iconName: "bell"
                            visible: !win.phone
                            badge: {
                                let n = 0
                                for (let i = 0; i < backend.reminders.length; ++i)
                                    if (!backend.reminders[i].fired)
                                        ++n
                                return n
                            }
                            tip: qsTr("Reminders") + "  (Ctrl+N)"
                            onClicked: reminderDrawer.open()
                        }
                        IconButton {
                            id: settingsButton
                            iconName: "sliders"
                            checked: settingsMenu.opened
                            tip: qsTr("Settings")
                            onClicked: settingsMenu.toggle()
                        }
                    }
                }

                // ── Book ───────────────────────────────────────────────
                Item {
                    id: bookArea
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    FormatBar {
                        id: formatBar
                        z: 10
                        anchors.top: parent.top
                        anchors.horizontalCenter: book.horizontalCenter
                        visible: !backend.coverMode && !win.inFrontSection
                    }

                    Item {
                        id: book
                        readonly property real topPad: (backend.coverMode || win.inFrontSection) ? (win.phone ? 4 : 10) : formatBar.height + (win.phone ? 4 : 8)
                        readonly property real sidePad: win.phone ? 6 : (win.compact ? 10 : 22)
                        readonly property real bottomPad: win.phone ? 6 : (win.compact ? 10 : 20)
                        readonly property real availW: Math.max(240, parent.width - sidePad * 2)
                        readonly property real availH: Math.max(240, parent.height - topPad - bottomPad)
                        // Keep natural notebook proportions across full screen, tablet, and phone.
                        width: win.phone
                               ? availW
                               : win.spread
                                 ? Math.min(availW, Math.max(920, availH * 1.56))
                                 : Math.min(availW, Math.max(540, availH * 0.80))
                        height: win.phone
                                ? availH
                                : win.spread
                                  ? Math.min(availH, Math.max(460, width / 1.15))
                                  : Math.min(availH, Math.max(440, width / 0.58))
                        x: Math.round((parent.width - width) / 2)
                        y: Math.round(topPad + (availH - height) / 2)
                        z: pageTurn.busy ? 2 : 0
                        visible: !backend.coverMode

                        readonly property int gap: win.spread ? 12 : 0
                        readonly property int spiralSpace: win.spread ? 0 : (win.phone ? 8 : 16)

                        PaperSheet {
                            id: singleSheet
                            objectName: "singleSheet"
                            x: book.spiralSpace
                            width: parent.width - book.spiralSpace
                            height: parent.height
                            visible: !win.spread
                            side: "single"
                            dayHeader: !win.inFrontSection
                            pageSlot: win.trackerSingleSlot
                            drawHere: !win.inFrontSection
                            pageSource: backend.frontSection === "habits"
                                        ? "qrc:/HabitTrackerPage.qml"
                                        : backend.frontSection === "yearly"
                                          ? "qrc:/YearlyLogPage.qml"
                                          : (backend.pageType === "agenda" ? "qrc:/AgendaPage.qml" : "qrc:/NotesPage.qml")
                            onTurn: function(delta) { win.turnDay(delta) }
                        }

                        PaperSheet {
                            id: leftSheet
                            objectName: "leftSheet"
                            width: (parent.width - book.gap) / 2
                            height: parent.height
                            visible: win.spread
                            side: "left"
                            dayHeader: !win.inFrontSection
                            pageSlot: 0
                            pageSource: backend.frontSection === "habits"
                                        ? "qrc:/HabitTrackerPage.qml"
                                        : backend.frontSection === "yearly"
                                          ? "qrc:/YearlyLogPage.qml"
                                          : "qrc:/AgendaPage.qml"
                            onTurn: function(delta) { win.turnDay(delta) }
                        }

                        PaperSheet {
                            id: rightSheet
                            objectName: "rightSheet"
                            x: (parent.width + book.gap) / 2
                            width: (parent.width - book.gap) / 2
                            height: parent.height
                            visible: win.spread
                            side: "right"
                            dayHeader: !win.inFrontSection
                            pageSlot: 1
                            drawHere: !win.inFrontSection
                            pageSource: backend.frontSection === "habits"
                                        ? "qrc:/HabitTrackerPage.qml"
                                        : backend.frontSection === "yearly"
                                          ? "qrc:/YearlyLogPage.qml"
                                          : "qrc:/NotesPage.qml"
                            onTurn: function(delta) { win.turnDay(delta) }
                        }

                        PageTurn {
                            id: pageTurn
                            anchors.fill: parent
                            z: 25
                            singlePage: singleSheet
                            leftPage: leftSheet
                            rightPage: rightSheet
                            spread: win.spread
                            stepFunc: win.stepBook
                            onTurnFinished: {
                                if (win.pendingMonthIntro) {
                                    win.pendingMonthIntro = false
                                    if (!backend.coverMode && backend.frontSection === ""
                                        && win.monthIntroEnabled && win.isFirstOfMonth(backend.date))
                                        win.showMonthIntro()
                                }
                            }
                        }

                        // The coil holds both halves of the open book, or
                        // runs down the bound edge of a single sheet.
                        SpiralBinding {
                            z: 20
                            x: win.spread ? (parent.width - width) / 2 : 0
                            width: win.phone ? 20 : (win.spread ? 44 : 34)
                            y: 18
                            height: parent.height - 36
                            twoPages: win.spread
                        }
                    }

                    // The opening sheet sits above the book until the user turns
                    // forward. It is a single sheet even in the wide spread so the
                    // year and the identity card get room to breathe.
                    CoverPage {
                        id: coverPage
                        anchors.fill: parent
                        anchors.topMargin: 4
                        anchors.bottomMargin: win.compact ? 8 : 16
                        // Stays up while it fades, so the planner appears
                        // through it instead of snapping in.
                        visible: backend.coverMode || coverFade.running
                        NumberAnimation {
                            id: coverFade
                            target: coverPage
                            property: "opacity"
                            from: 1
                            to: 0
                            duration: 320
                            easing.type: Easing.OutCubic
                        }
                        Connections {
                            target: backend
                            function onCoverModeChanged() {
                                if (backend.coverMode) {
                                    coverFade.stop()
                                    coverPage.opacity = 1
                                } else {
                                    coverFade.restart()
                                }
                            }
                        }
                    }

                    MonthIntro {
                        id: monthIntro
                        anchors.fill: parent
                        z: 30
                    }

                    // Toasts: reminders, save notices and short hints.
                    Rectangle {
                        id: toastBox
                        property bool shown: false
                        z: 40
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: shown ? parent.height - height - 28 : parent.height + 10
                        opacity: shown ? 1 : 0
                        width: Math.min(toastRow.implicitWidth + 36, parent.width - 32)
                        height: 44
                        radius: 22
                        color: ui.overlay
                        border.color: ui.borderStrong
                        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        Row {
                            id: toastRow
                            anchors.centerIn: parent
                            spacing: 10
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8
                                height: 8
                                radius: 4
                                color: theme.accent
                            }
                            Text {
                                id: toastText
                                anchors.verticalCenter: parent.verticalCenter
                                color: ui.text
                                font.pixelSize: 13
                                elide: Text.ElideRight
                                width: Math.min(implicitWidth, toastBox.parent.width - 90)
                            }
                        }
                        Timer {
                            id: toastTimer
                            interval: 4200
                            onTriggered: toastBox.shown = false
                        }
                    }
                }

                // ── Phone bottom navigation bar (thumb-reachable) ──────
                Rectangle {
                    id: phoneNavBar
                    objectName: "phoneNavBar"
                    visible: win.phone
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    color: ui.surface
                    Rectangle { width: parent.width; height: 1; color: ui.border }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 2

                        IconButton {
                            Layout.fillWidth: true
                            iconName: "chevron-left"
                            tip: qsTr("Previous day")
                            onClicked: win.turnDay(-1)
                        }
                        IconButton {
                            Layout.fillWidth: true
                            label: qsTr("Today")
                            onClicked: backend.goToday()
                        }
                        IconButton {
                            Layout.fillWidth: true
                            iconName: "chevron-right"
                            tip: qsTr("Next day")
                            onClicked: win.turnDay(1)
                        }
                        IconButton {
                            Layout.fillWidth: true
                            iconName: "list"
                            checked: backend.frontSection === "yearly"
                            tip: qsTr("Yearly Log")
                            onClicked: {
                                if (backend.frontSection === "yearly")
                                    backend.openNotebook()
                                else {
                                    win.trackerSingleSlot = 0
                                    backend.openFrontSection("yearly", backend.yearlySpread)
                                }
                            }
                        }
                        IconButton {
                            Layout.fillWidth: true
                            iconName: "grid"
                            checked: backend.frontSection === "habits"
                            tip: qsTr("Habit Tracker")
                            onClicked: {
                                if (backend.frontSection === "habits")
                                    backend.openNotebook()
                                else {
                                    win.trackerSingleSlot = 0
                                    backend.openFrontSection("habits", backend.habitSpread)
                                }
                            }
                        }
                        IconButton {
                            Layout.fillWidth: true
                            iconName: "book"
                            checked: backend.coverMode
                            tip: qsTr("Cover page")
                            onClicked: backend.coverMode ? backend.openNotebook() : backend.showCover()
                        }
                        IconButton {
                            Layout.fillWidth: true
                            iconName: "bell"
                            badge: remindersButton.badge
                            tip: qsTr("Reminders")
                            onClicked: reminderDrawer.open()
                        }
                    }
                }
            }
        }

        Connections {
            target: backend
            function onReminderTriggered(title) { win.toast(qsTr("Reminder") + ": " + title) }
            function onStatusChanged() {
                if (backend.status !== "")
                    win.toast(backend.status)
            }
            function onCoverModeChanged() {
                if (backend.coverMode) {
                    win.startDrawing(false)
                    win.stickerGlyph = ""
                    win.placeTextMode = false
                    win.clearNoteSelection()
                    win.pendingMonthIntro = false
                    monthIntro.hide()
                } else {
                    win.maybeShowMonthIntro()
                }
            }
            function onFrontSectionChanged() {
                if (backend.frontSection !== "") {
                    win.pendingMonthIntro = false
                    monthIntro.hide()
                } else {
                    win.maybeShowMonthIntro()
                }
            }
            function onDateChanged() { win.maybeShowMonthIntro() }
            function onSoundEnabledChanged() { prefs.sound = backend.soundEnabled }
        }

        // Slide-over sidebar drawer on phone & tablet (swipeable from left edge).
        Drawer {
            id: sidebarDrawer
            objectName: "sidebarDrawer"
            edge: Qt.LeftEdge
            interactive: win.width < 1000
            dragMargin: win.width < 1000 ? 20 : 0
            width: Math.min(300, win.width * 0.85)
            height: win.height
            z: 35
            Overlay.modal: Rectangle { color: "#88000000" }
            background: Rectangle { color: ui.sunk }

            Sidebar {
                anchors.fill: parent
            }

            Connections {
                target: backend
                function onDateChanged() { if (sidebarDrawer.opened) sidebarDrawer.close() }
                function onCoverModeChanged() { if (sidebarDrawer.opened) sidebarDrawer.close() }
                function onFrontSectionChanged() { if (sidebarDrawer.opened) sidebarDrawer.close() }
            }
        }

        SearchPanel {
            id: searchPanel
        }

        ReminderDrawer {
            id: reminderDrawer
            objectName: "reminderDrawer"
            z: 30
        }

        HelpOverlay {
            z: 40
        }


        DatePicker {
            id: datePicker
            objectName: "datePicker"
            z: 50
        }

        FileDialog {
            id: exportDialog
            title: qsTr("Export everything")
            fileMode: FileDialog.SaveFile
            defaultSuffix: "zip"
            nameFilters: [qsTr("Zip archive") + " (*.zip)"]
            currentFolder: StandardPaths.writableLocation(StandardPaths.DocumentsLocation)
            selectedFile: currentFolder + "/" + backend.suggestedArchiveName()
            onAccepted: backend.exportArchive(selectedFile)
        }

        FileDialog {
            id: importDialog
            title: qsTr("Import from a .zip")
            fileMode: FileDialog.OpenFile
            nameFilters: [qsTr("Zip archive") + " (*.zip)"]
            onAccepted: importConfirm.open()
        }

        // Import replaces what is here, so it asks once and says what happens.
        Dialog {
            id: importConfirm
            objectName: "importConfirm"
            anchors.centerIn: Overlay.overlay
            width: Math.min(440, win.width - 40)
            modal: true
            padding: 24
            Overlay.modal: Rectangle { color: "#99000000" }
            background: Rectangle {
                radius: ui.radiusLg
                color: ui.overlay
                border.color: ui.borderStrong
            }
            contentItem: ColumnLayout {
                spacing: 12
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Replace your planners with this file?")
                    color: ui.text
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    text: qsTr("Your current planners are saved to a backup first, so you can go back.")
                    color: ui.textBody
                    font.pixelSize: 13
                    lineHeight: 1.3
                    wrapMode: Text.Wrap
                }
                RowLayout {
                    Layout.topMargin: 8
                    Layout.fillWidth: true
                    spacing: 8
                    Item { Layout.fillWidth: true }
                    IconButton {
                        label: qsTr("Cancel")
                        tint: ui.textMuted
                        onClicked: importConfirm.close()
                    }
                    AbstractButton {
                        implicitWidth: importLabel.implicitWidth + 32
                        implicitHeight: 36
                        hoverEnabled: true
                        onClicked: {
                            importConfirm.close()
                            win.startDrawing(false)
                            backend.importArchive(importDialog.selectedFile)
                        }
                        background: Rectangle {
                            radius: 18
                            color: theme.accent
                            opacity: parent.hovered ? 0.9 : 1
                        }
                        contentItem: Text {
                            id: importLabel
                            text: qsTr("Replace and import")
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

        SettingsMenu {
            id: settingsMenu
            anchorItem: settingsButton
        }
    }

    onDrawModeChanged: {
        if (!drawMode && drawTool === "eraser")
            drawTool = "pen"
        clearSelection()
    }
    onStickerGlyphChanged: {
        if (stickerGlyph !== "") {
            placeTextMode = false
            toast(qsTr("Click on the page to place the sticker. Esc cancels."))
        }
    }
    onPlaceTextModeChanged: {
        if (placeTextMode) {
            stickerGlyph = ""
            startDrawing(false)
            clearSelection()
            toast(qsTr("Click anywhere on the page to add text. Esc cancels."))
        }
    }

    Component.onCompleted: {
        // A split-screen window may start in half a monitor; never open larger
        // than the screen it is placed on.
        if (width > Screen.width - 32)
            width = Screen.width - 32
        if (height > Screen.height - 32)
            height = Screen.height - 32
        backend.setSoundEnabled(prefs.sound)
        backend.playPageSound()
    }
}
