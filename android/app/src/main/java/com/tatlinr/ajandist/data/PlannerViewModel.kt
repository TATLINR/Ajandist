package com.tatlinr.ajandist.data

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.UUID

enum class AppSection {
    COVER, DAILY, YEARLY, HABITS
}

enum class DrawTool {
    PEN, HIGHLIGHTER, ERASER
}

data class PlannerUiState(
    val notebooks: List<NotebookMeta> = listOf(NotebookMeta("default", "Ajandam")),
    val activeNotebookId: String = "default",
    val snapshot: PlannerSnapshot = PlannerSnapshot(),
    val selectedDate: LocalDate = LocalDate.now(),
    val section: AppSection = AppSection.COVER,
    val darkPage: Boolean = false,
    val drawMode: Boolean = false,
    val drawTool: DrawTool = DrawTool.PEN,
    val penColorHex: String = "#3F6F95",
    val penWidth: Float = 5f,
    val searchQuery: String = "",
    val statusMessage: String? = null,
    val showYearEndPrompt: Boolean = false
) {
    val dateKey: String get() = selectedDate.toString()
    val currentPage: DayPage get() = snapshot.pages[dateKey] ?: DayPage()
    val activeNotebookName: String
        get() = notebooks.firstOrNull { it.id == activeNotebookId }?.name ?: "Ajandam"
    val activeRemindersCount: Int
        get() = snapshot.reminders.count { !it.fired }
}

class PlannerViewModel(application: Application) : AndroidViewModel(application) {
    private val repo = PlannerRepository(application)
    private val undoStack = mutableListOf<List<StrokeData>>()
    private val redoStack = mutableListOf<List<StrokeData>>()

    private val _state = MutableStateFlow(loadInitialState())
    val state: StateFlow<PlannerUiState> = _state.asStateFlow()

    private fun loadInitialState(): PlannerUiState {
        val notebooks = repo.loadNotebooks()
        val firstId = notebooks.first().id
        val snap = repo.loadSnapshot(firstId)
        val today = LocalDate.now()
        val initialDate = if (today.year == snap.cover.year) today else LocalDate.of(snap.cover.year, 1, 1)
        return PlannerUiState(
            notebooks = notebooks,
            activeNotebookId = firstId,
            snapshot = snap,
            selectedDate = initialDate,
            section = AppSection.COVER
        )
    }

    private fun updateSnapshot(transform: (PlannerSnapshot) -> PlannerSnapshot) {
        _state.update { current ->
            val updated = transform(current.snapshot)
            repo.saveSnapshot(current.activeNotebookId, updated)
            current.copy(snapshot = updated)
        }
    }

    private fun updateCurrentPage(transform: (DayPage) -> DayPage) {
        val key = _state.value.dateKey
        updateSnapshot { snap ->
            val page = snap.pages[key] ?: DayPage()
            snap.copy(pages = snap.pages + (key to transform(page)))
        }
    }

    fun selectSection(section: AppSection) {
        _state.update { it.copy(section = section, drawMode = false) }
        if (section != AppSection.COVER && !_state.value.snapshot.cover.yearLocked) {
            updateSnapshot { it.copy(cover = it.cover.copy(yearLocked = true)) }
        }
    }

    fun openPlanner() = selectSection(AppSection.DAILY)

    private fun yearStart(snap: PlannerSnapshot = _state.value.snapshot): LocalDate =
        LocalDate.of(snap.cover.year, 1, 1)

    private fun yearEnd(snap: PlannerSnapshot = _state.value.snapshot): LocalDate =
        LocalDate.of(snap.cover.year, 12, 31)

    fun selectDate(date: LocalDate) {
        val start = yearStart()
        val end = yearEnd()
        if (date.isAfter(end)) {
            _state.update { it.copy(selectedDate = end, showYearEndPrompt = true) }
            return
        }
        val clamped = if (date.isBefore(start)) start else date
        undoStack.clear()
        redoStack.clear()
        _state.update { it.copy(selectedDate = clamped, section = AppSection.DAILY, showYearEndPrompt = false) }
    }

    fun stepDay(delta: Long) {
        val cur = _state.value.selectedDate
        val next = cur.plusDays(delta)
        val start = yearStart()
        val end = yearEnd()
        if (next.isAfter(end)) {
            _state.update { it.copy(showYearEndPrompt = true) }
            return
        }
        if (next.isBefore(start)) {
            showStatus("Bu ajanda yalnızca ${_state.value.snapshot.cover.year} yılını kapsar.")
            return
        }
        selectDate(next)
    }

    fun goToday() {
        val today = LocalDate.now()
        val start = yearStart()
        val end = yearEnd()
        val target = when {
            today.isBefore(start) -> start
            today.isAfter(end) -> end
            else -> today
        }
        selectDate(target)
    }

    fun dismissYearEndPrompt() {
        _state.update { it.copy(showYearEndPrompt = false) }
    }

    fun toggleDarkPage() {
        _state.update { it.copy(darkPage = !it.darkPage) }
    }

    // Cover updates
    fun updateCover(transform: (CoverData) -> CoverData) {
        updateSnapshot { it.copy(cover = transform(it.cover)) }
    }

    fun selectCoverDesign(designId: String) {
        updateCover { it.copy(design = designId) }
        showStatus("Kapak güncellendi")
    }

    // Notebook management
    fun selectNotebook(id: String) {
        val snap = repo.loadSnapshot(id)
        val today = LocalDate.now()
        val date = if (today.year == snap.cover.year) today else LocalDate.of(snap.cover.year, 1, 1)
        _state.update {
            it.copy(activeNotebookId = id, snapshot = snap, selectedDate = date, section = AppSection.COVER)
        }
    }

    fun createNotebook(name: String, year: Int? = null) {
        val targetYear = year ?: LocalDate.now().year.coerceAtLeast(2026)
        val clean = name.trim().ifEmpty { "Ajandam $targetYear" }.take(32)
        val id = UUID.randomUUID().toString().take(8)
        val updatedList = _state.value.notebooks + NotebookMeta(id, clean)
        repo.saveNotebooks(updatedList)
        val fresh = PlannerSnapshot(cover = CoverData(year = targetYear))
        repo.saveSnapshot(id, fresh)
        val today = LocalDate.now()
        val initialDate = if (today.year == targetYear) today else LocalDate.of(targetYear, 1, 1)
        _state.update {
            it.copy(
                notebooks = updatedList,
                activeNotebookId = id,
                snapshot = fresh,
                selectedDate = initialDate,
                section = AppSection.COVER,
                showYearEndPrompt = false,
                statusMessage = "$clean oluşturuldu"
            )
        }
    }

    // Page content
    fun setPageType(type: String) = updateCurrentPage { it.copy(type = type) }
    fun setFontStyle(style: String) = updateCurrentPage { it.copy(style = style) }
    fun stepFontSize(delta: Int) = updateCurrentPage { it.copy(size = (it.size + delta).coerceIn(12, 24)) }
    fun setInkColor(hex: String) = updateCurrentPage { it.copy(inkHex = hex) }
    fun setPageText(text: String) = updateCurrentPage { it.copy(text = text) }

    fun setSlotText(hour: String, text: String) {
        updateCurrentPage { page ->
            val next = page.slots.toMutableMap()
            if (text.isBlank()) next.remove(hour) else next[hour] = text
            page.copy(slots = next)
        }
    }

    // Todos
    fun addTodo(text: String) {
        val clean = text.trim().take(160)
        if (clean.isEmpty()) return
        updateCurrentPage { page ->
            page.copy(todos = page.todos + TodoItem(UUID.randomUUID().toString().take(8), clean))
        }
    }

    fun toggleTodo(id: String) {
        updateCurrentPage { page ->
            page.copy(todos = page.todos.map { if (it.id == id) it.copy(done = !it.done) else it })
        }
    }

    fun removeTodo(id: String) {
        updateCurrentPage { page ->
            page.copy(todos = page.todos.filterNot { it.id == id })
        }
    }

    fun carryUnfinishedToTomorrow() {
        if (!_state.value.selectedDate.isBefore(yearEnd())) {
            _state.update { it.copy(showYearEndPrompt = true) }
            return
        }
        val currentKey = _state.value.dateKey
        val nextKey = _state.value.selectedDate.plusDays(1).toString()
        val currentTodos = _state.value.currentPage.todos
        val unfinished = currentTodos.filter { !it.done && !it.carried }
        if (unfinished.isEmpty()) return
        updateSnapshot { snap ->
            val curPage = snap.pages[currentKey] ?: DayPage()
            val nextPage = snap.pages[nextKey] ?: DayPage()
            val existingTexts = nextPage.todos.map { it.text }.toSet()
            val toAdd = unfinished.filter { it.text !in existingTexts }.map {
                TodoItem(UUID.randomUUID().toString().take(8), it.text, done = false, carried = false)
            }
            val markedCur = curPage.copy(
                todos = curPage.todos.map { if (!it.done) it.copy(carried = true) else it }
            )
            snap.copy(
                pages = snap.pages + (currentKey to markedCur) + (nextKey to nextPage.copy(todos = nextPage.todos + toAdd))
            )
        }
        showStatus("Yarına aktarıldı: ${unfinished.size}")
    }

    // Labels
    fun toggleLabel(labelId: String) {
        updateCurrentPage { page ->
            val next = if (labelId in page.labels) page.labels - labelId else page.labels + labelId
            page.copy(labels = next)
        }
    }

    // Drawing
    fun setDrawMode(enabled: Boolean) {
        _state.update { it.copy(drawMode = enabled) }
    }

    fun setDrawTool(tool: DrawTool) {
        _state.update { it.copy(drawTool = tool) }
    }

    fun setPenColor(hex: String) {
        _state.update { it.copy(penColorHex = hex) }
    }

    fun setPenWidth(width: Float) {
        _state.update { it.copy(penWidth = width.coerceIn(2f, 28f)) }
    }

    fun addStroke(stroke: StrokeData) {
        undoStack.add(_state.value.currentPage.strokes)
        redoStack.clear()
        updateCurrentPage { it.copy(strokes = it.strokes + stroke) }
    }

    fun eraseNear(nx: Float, ny: Float, radius: Float = 0.045f) {
        val current = _state.value.currentPage.strokes
        val filtered = current.filter { stroke ->
            stroke.points.none { pt ->
                val dx = pt.x - nx
                val dy = pt.y - ny
                (dx * dx + dy * dy) < radius * radius
            }
        }
        if (filtered.size != current.size) {
            undoStack.add(current)
            redoStack.clear()
            updateCurrentPage { it.copy(strokes = filtered) }
        }
    }

    fun undoStroke() {
        val prev = undoStack.removeLastOrNull() ?: return
        redoStack.add(_state.value.currentPage.strokes)
        updateCurrentPage { it.copy(strokes = prev) }
    }

    fun redoStroke() {
        val next = redoStack.removeLastOrNull() ?: return
        undoStack.add(_state.value.currentPage.strokes)
        updateCurrentPage { it.copy(strokes = next) }
    }

    fun clearStrokes() {
        if (_state.value.currentPage.strokes.isEmpty()) return
        undoStack.add(_state.value.currentPage.strokes)
        redoStack.clear()
        updateCurrentPage { it.copy(strokes = emptyList()) }
    }

    // Stickers & Note cards
    fun addSticker(glyph: String) {
        val count = _state.value.currentPage.stickers.size
        val spots = listOf(0.74f to 0.26f, 0.26f to 0.34f, 0.72f to 0.62f, 0.30f to 0.68f)
        val (sx, sy) = spots[count % spots.size]
        updateCurrentPage { page ->
            page.copy(stickers = page.stickers + StickerItem(UUID.randomUUID().toString().take(8), glyph = glyph, x = sx, y = sy))
        }
    }

    fun addImageSticker(assetPath: String) {
        val count = _state.value.currentPage.stickers.size
        val spots = listOf(0.72f to 0.28f, 0.28f to 0.36f, 0.70f to 0.62f, 0.32f to 0.66f)
        val (sx, sy) = spots[count % spots.size]
        updateCurrentPage { page ->
            page.copy(stickers = page.stickers + StickerItem(UUID.randomUUID().toString().take(8), assetPath = assetPath, x = sx, y = sy, scale = 1.0f))
        }
    }

    fun moveSticker(id: String, nx: Float, ny: Float) {
        updateCurrentPage { page ->
            page.copy(
                stickers = page.stickers.map {
                    if (it.id == id) it.copy(x = nx.coerceIn(0.06f, 0.94f), y = ny.coerceIn(0.06f, 0.94f)) else it
                }
            )
        }
    }

    fun scaleSticker(id: String, delta: Float) {
        updateCurrentPage { page ->
            page.copy(
                stickers = page.stickers.map {
                    if (it.id == id) it.copy(scale = (it.scale + delta).coerceIn(0.55f, 2.4f)) else it
                }
            )
        }
    }

    fun removeSticker(id: String) {
        updateCurrentPage { page -> page.copy(stickers = page.stickers.filterNot { it.id == id }) }
    }

    fun addNoteCard(style: String = "lined") {
        updateCurrentPage { page ->
            page.copy(notes = page.notes + NoteCardItem(UUID.randomUUID().toString().take(8), "", style))
        }
    }

    fun updateNoteCard(id: String, text: String) {
        updateCurrentPage { page ->
            page.copy(notes = page.notes.map { if (it.id == id) it.copy(text = text) else it })
        }
    }

    fun removeNoteCard(id: String) {
        updateCurrentPage { page -> page.copy(notes = page.notes.filterNot { it.id == id }) }
    }

    // Habits
    fun addHabit(name: String, colorHex: String) {
        val clean = name.trim().take(40)
        if (clean.isEmpty()) return
        updateSnapshot { snap ->
            snap.copy(habits = snap.habits + HabitRow(UUID.randomUUID().toString().take(8), clean, colorHex))
        }
    }

    fun toggleHabitDay(habitId: String, isoDate: String) {
        updateSnapshot { snap ->
            snap.copy(
                habits = snap.habits.map { h ->
                    if (h.id != habitId) h
                    else {
                        val next = if (isoDate in h.doneDays) h.doneDays - isoDate else h.doneDays + isoDate
                        h.copy(doneDays = next)
                    }
                }
            )
        }
    }

    fun removeHabit(habitId: String) {
        updateSnapshot { snap -> snap.copy(habits = snap.habits.filterNot { it.id == habitId }) }
    }

    // Yearly log
    fun updateYearlyMonth(month: Int, text: String, highlightHex: String? = null) {
        updateSnapshot { snap ->
            val cur = snap.yearly[month] ?: YearlyEntry()
            val next = cur.copy(text = text, highlightHex = highlightHex ?: cur.highlightHex)
            snap.copy(yearly = snap.yearly + (month to next))
        }
    }

    // Reminders
    fun addReminder(title: String, minutesFromNow: Long? = null, customWhen: String = "") {
        val clean = title.trim().take(180)
        if (clean.isEmpty()) return
        val fmt = DateTimeFormatter.ofPattern("dd.MM.yyyy HH:mm")
        val whenStr = when {
            minutesFromNow != null -> LocalDateTime.now().plusMinutes(minutesFromNow).format(fmt)
            customWhen.isNotBlank() -> customWhen.trim()
            else -> LocalDateTime.now().plusHours(1).format(fmt)
        }
        updateSnapshot { snap ->
            snap.copy(reminders = snap.reminders + ReminderItem(UUID.randomUUID().toString().take(8), clean, whenStr))
        }
        showStatus("Hatırlatıcı eklendi")
    }

    fun removeReminder(id: String) {
        updateSnapshot { snap -> snap.copy(reminders = snap.reminders.filterNot { it.id == id }) }
    }

    // Search
    fun searchDays(query: String): List<Pair<LocalDate, String>> {
        val q = query.trim().lowercase()
        if (q.isEmpty()) return emptyList()
        return _state.value.snapshot.pages.entries.mapNotNull { (iso, page) ->
            val hit = page.text.takeIf { it.lowercase().contains(q) }
                ?: page.slots.values.firstOrNull { it.lowercase().contains(q) }
                ?: page.todos.firstOrNull { it.text.lowercase().contains(q) }?.text
            if (hit != null) runCatching { LocalDate.parse(iso) to hit.take(70) }.getOrNull() else null
        }.sortedByDescending { it.first }
    }

    fun showStatus(msg: String) {
        _state.update { it.copy(statusMessage = msg) }
    }

    fun clearStatus() {
        _state.update { it.copy(statusMessage = null) }
    }
}
