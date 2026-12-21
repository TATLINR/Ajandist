package com.tatlinr.ajandist.ui.screens

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.EmojiEmotions
import androidx.compose.material.icons.rounded.StickyNote2
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tatlinr.ajandist.data.DEFAULT_HOURS
import com.tatlinr.ajandist.data.DEFAULT_LABELS
import com.tatlinr.ajandist.data.DayPage
import com.tatlinr.ajandist.data.DrawTool
import com.tatlinr.ajandist.data.PlannerUiState
import com.tatlinr.ajandist.data.PlannerViewModel
import com.tatlinr.ajandist.data.StrokeData
import com.tatlinr.ajandist.data.StrokePoint
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import com.tatlinr.ajandist.ui.theme.parseColorHex
import java.time.LocalDate
import java.time.LocalTime
import java.time.format.TextStyle as DateTextStyle
import java.util.Locale
import kotlin.math.roundToInt

private val PEN_COLORS = listOf("#27211B", "#3F6F95", "#B3394D", "#4F8A5B", "#C88A32", "#7E57C2", "#F7E052")
private val EMOJI_STICKERS = listOf("⭐", "❤️", "✅", "🎉", "📌", "💡", "🔥", "🌱", "🌸", "☕", "📚", "🎯", "🏃", "🎵", "✈️", "🎂", "☀️", "🌙", "🍀", "💪")
private val FONT_STYLES = listOf(
    "book" to "Kitap",
    "hand" to "El Yazısı",
    "cursive" to "Bitişik",
    "print" to "Baskı",
    "typewriter" to "Daktilo",
    "plain" to "Düz"
)

@Composable
fun DailyPlannerScreen(
    state: PlannerUiState,
    isTablet: Boolean,
    vm: PlannerViewModel
) {
    val page = state.currentPage
    var showStickerDialog by remember { mutableStateOf(false) }

    Column(modifier = Modifier.fillMaxSize()) {
        // Horizontal touch-scrollable Format / Draw toolbar
        FormatToolbar(
            state = state,
            isTablet = isTablet,
            vm = vm,
            onOpenStickers = { showStickerDialog = true }
        )

        // Main Book Area: Tablet = Two-Page Spiral Spread, Phone = Single Page
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = if (isTablet) 16.dp else 8.dp, vertical = 6.dp)
        ) {
            if (isTablet) {
                Row(modifier = Modifier.fillMaxSize()) {
                    PaperCard(
                        darkPage = state.darkPage,
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                    ) {
                        DayHeader(state.selectedDate, page, state.darkPage)
                        AgendaContent(
                            selectedDate = state.selectedDate,
                            page = page,
                            darkPage = state.darkPage,
                            onSlotChange = vm::setSlotText
                        )
                    }

                    // Metallic Spiral Spine
                    SpiralDivider(modifier = Modifier.width(20.dp).fillMaxHeight())

                    PaperCard(
                        darkPage = state.darkPage,
                        modifier = Modifier
                            .weight(1f)
                            .fillMaxHeight()
                    ) {
                        NotesAndCanvasContent(
                            state = state,
                            page = page,
                            vm = vm
                        )
                    }
                }
            } else {
                PaperCard(
                    darkPage = state.darkPage,
                    modifier = Modifier.fillMaxSize()
                ) {
                    DayHeader(state.selectedDate, page, state.darkPage)
                    if (page.type == "agenda") {
                        AgendaContent(
                            selectedDate = state.selectedDate,
                            page = page,
                            darkPage = state.darkPage,
                            onSlotChange = vm::setSlotText
                        )
                    } else {
                        NotesAndCanvasContent(
                            state = state,
                            page = page,
                            vm = vm
                        )
                    }
                }
            }
        }
    }

    if (showStickerDialog) {
        AlertDialog(
            onDismissRequest = { showStickerDialog = false },
            containerColor = AjandistColors.Raised,
            title = { Text("Çıkartma & Not Kartı", color = AjandistColors.Text, fontSize = 17.sp) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    EMOJI_STICKERS.chunked(5).forEach { row ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceEvenly
                        ) {
                            row.forEach { emoji ->
                                Box(
                                    modifier = Modifier
                                        .size(44.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(AjandistColors.Surface)
                                        .clickable {
                                            if (!isTablet && page.type == "agenda") vm.setPageType("lines")
                                            vm.addSticker(emoji)
                                            showStickerDialog = false
                                        },
                                    contentAlignment = Alignment.Center
                                ) {
                                    Text(emoji, fontSize = 22.sp)
                                }
                            }
                        }
                    }
                    HorizontalDivider(color = AjandistColors.Border)
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        TextButton(onClick = {
                            if (!isTablet && page.type == "agenda") vm.setPageType("lines")
                            vm.addNoteCard("lined")
                            showStickerDialog = false
                        }) {
                            Icon(Icons.Rounded.StickyNote2, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Çizgili Kart")
                        }
                        TextButton(onClick = {
                            if (!isTablet && page.type == "agenda") vm.setPageType("lines")
                            vm.addNoteCard("kraft")
                            showStickerDialog = false
                        }) {
                            Icon(Icons.Rounded.StickyNote2, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Kraft Kart")
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { showStickerDialog = false }) { Text("Kapat") }
            }
        )
    }
}

@Composable
private fun FormatToolbar(
    state: PlannerUiState,
    isTablet: Boolean,
    vm: PlannerViewModel,
    onOpenStickers: () -> Unit
) {
    val page = state.currentPage
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .padding(horizontal = 10.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        if (!state.drawMode) {
            val pageTypes = if (isTablet) {
                listOf("lines" to "Çizgili", "grid" to "Kareli", "dots" to "Noktalı", "blank" to "Boş")
            } else {
                listOf("agenda" to "Ajanda", "lines" to "Çizgili", "grid" to "Kareli", "dots" to "Noktalı", "blank" to "Boş")
            }
            pageTypes.forEach { (id, label) ->
                FilterChip(
                    selected = page.type == id,
                    onClick = { vm.setPageType(id) },
                    label = { Text(label, fontSize = 12.sp) },
                    colors = FilterChipDefaults.filterChipColors(
                        selectedContainerColor = AjandistColors.Foil.copy(alpha = 0.22f),
                        selectedLabelColor = AjandistColors.Foil
                    )
                )
            }

            // Font style cycler
            val currentStyleLabel = FONT_STYLES.firstOrNull { it.first == page.style }?.second ?: "Kitap"
            FilterChip(
                selected = false,
                onClick = {
                    val idx = FONT_STYLES.indexOfFirst { it.first == page.style }
                    val next = FONT_STYLES[(idx + 1) % FONT_STYLES.size].first
                    vm.setFontStyle(next)
                },
                label = { Text("Yazı: $currentStyleLabel", fontSize = 12.sp) }
            )

            // Font size - / +
            TextButton(onClick = { vm.stepFontSize(-1) }) { Text("A−", fontSize = 13.sp) }
            TextButton(onClick = { vm.stepFontSize(+1) }) { Text("A+", fontSize = 13.sp) }

            IconButton(onClick = onOpenStickers) {
                Icon(Icons.Rounded.EmojiEmotions, contentDescription = "Çıkartmalar", tint = AjandistColors.Text)
            }
            FilterChip(
                selected = false,
                onClick = {
                    if (!isTablet && page.type == "agenda") vm.setPageType("lines")
                    vm.setDrawMode(true)
                },
                leadingIcon = { Icon(Icons.Rounded.Brush, contentDescription = null, modifier = Modifier.size(16.dp)) },
                label = { Text("Çiz", fontSize = 12.sp) }
            )
        } else {
            FilterChip(
                selected = state.drawTool == DrawTool.PEN,
                onClick = { vm.setDrawTool(DrawTool.PEN) },
                label = { Text("Kalem", fontSize = 12.sp) }
            )
            FilterChip(
                selected = state.drawTool == DrawTool.HIGHLIGHTER,
                onClick = { vm.setDrawTool(DrawTool.HIGHLIGHTER) },
                label = { Text("Fosforlu", fontSize = 12.sp) }
            )
            FilterChip(
                selected = state.drawTool == DrawTool.ERASER,
                onClick = { vm.setDrawTool(DrawTool.ERASER) },
                label = { Text("Silgi", fontSize = 12.sp) }
            )
            PEN_COLORS.forEach { hex ->
                val c = parseColorHex(hex, Color.Black)
                val selected = state.penColorHex.equals(hex, ignoreCase = true)
                Box(
                    modifier = Modifier
                        .size(24.dp)
                        .clip(CircleShape)
                        .background(c)
                        .border(if (selected) 2.dp else 1.dp, if (selected) AjandistColors.Foil else Color.White.copy(alpha = 0.3f), CircleShape)
                        .clickable { vm.setPenColor(hex) }
                )
            }
            IconButton(onClick = vm::undoStroke) {
                Icon(Icons.AutoMirrored.Rounded.Undo, contentDescription = "Geri al", tint = AjandistColors.Text)
            }
            IconButton(onClick = vm::redoStroke) {
                Icon(Icons.AutoMirrored.Rounded.Redo, contentDescription = "Yinele", tint = AjandistColors.Text)
            }
            IconButton(onClick = vm::clearStrokes) {
                Icon(Icons.Rounded.DeleteOutline, contentDescription = "Temizle", tint = AjandistColors.Danger)
            }
            FilterChip(
                selected = true,
                onClick = { vm.setDrawMode(false) },
                leadingIcon = { Icon(Icons.Rounded.Check, contentDescription = null, modifier = Modifier.size(16.dp)) },
                label = { Text("Bitti", fontSize = 12.sp) }
            )
        }
    }
}

@Composable
private fun PaperCard(
    darkPage: Boolean,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit
) {
    val bg = if (darkPage) AjandistColors.PaperDark else AjandistColors.PaperLight
    val border = if (darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(bg)
            .border(1.dp, border, RoundedCornerShape(14.dp))
            .padding(14.dp)
    ) {
        content()
    }
}

@Composable
private fun SpiralDivider(modifier: Modifier = Modifier) {
    Column(
        modifier = modifier.padding(vertical = 20.dp),
        verticalArrangement = Arrangement.SpaceEvenly,
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        repeat(10) {
            Box(
                modifier = Modifier
                    .width(16.dp)
                    .height(6.dp)
                    .clip(RoundedCornerShape(3.dp))
                    .background(AjandistColors.Foil.copy(alpha = 0.7f))
            )
        }
    }
}

@Composable
private fun DayHeader(date: LocalDate, page: DayPage, darkPage: Boolean) {
    val ink = if (darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val soft = if (darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val rule = if (darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule
    val tr = Locale("tr", "TR")
    val dayName = date.dayOfWeek.getDisplayName(DateTextStyle.FULL, tr)
    val monthName = date.month.getDisplayName(DateTextStyle.FULL, tr)

    Row(
        modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Row(verticalAlignment = Alignment.Bottom, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            Text(
                text = "%02d".format(date.dayOfMonth),
                color = ink,
                fontFamily = AjandistFonts.Playfair,
                fontSize = 30.sp,
                fontWeight = FontWeight.Bold
            )
            Column {
                Text(dayName.replaceFirstChar { it.uppercase(tr) }, color = ink, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
                Text("${monthName.replaceFirstChar { it.uppercase(tr) }} ${date.year}", color = soft, fontSize = 11.sp)
            }
        }
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            page.labels.forEach { id ->
                val def = DEFAULT_LABELS.firstOrNull { it.id == id } ?: return@forEach
                val c = parseColorHex(def.colorHex, AjandistColors.Foil)
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(c.copy(alpha = 0.18f))
                        .padding(horizontal = 8.dp, vertical = 3.dp)
                ) {
                    Text(def.title, color = c, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }
    }
    HorizontalDivider(color = rule)
}

@Composable
private fun AgendaContent(
    selectedDate: LocalDate,
    page: DayPage,
    darkPage: Boolean,
    onSlotChange: (String, String) -> Unit
) {
    val ink = if (darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val soft = if (darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val rule = if (darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule
    val isToday = selectedDate == LocalDate.now()
    val currentHour = LocalTime.now().hour
    val fontFamily = AjandistFonts.forStyle(page.style)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(top = 6.dp)
    ) {
        DEFAULT_HOURS.forEach { hour ->
            val hInt = hour.substring(0, 2).toIntOrNull() ?: -1
            val highlight = isToday && hInt == currentHour
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(if (highlight) AjandistColors.Foil.copy(alpha = 0.16f) else Color.Transparent, RoundedCornerShape(6.dp))
                    .padding(vertical = 8.dp, horizontal = 4.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Text(
                    text = hour,
                    color = if (highlight) AjandistColors.Cloth else soft,
                    fontFamily = AjandistFonts.Courier,
                    fontSize = 12.sp,
                    fontWeight = if (highlight) FontWeight.Bold else FontWeight.Normal,
                    modifier = Modifier.width(48.dp)
                )
                BasicTextField(
                    value = page.slots[hour] ?: "",
                    onValueChange = { onSlotChange(hour, it) },
                    textStyle = TextStyle(color = ink, fontFamily = fontFamily, fontSize = page.size.sp),
                    cursorBrush = SolidColor(AjandistColors.Foil),
                    modifier = Modifier.fillMaxWidth()
                )
            }
            HorizontalDivider(color = rule)
        }
    }
}

@Composable
private fun NotesAndCanvasContent(
    state: PlannerUiState,
    page: DayPage,
    vm: PlannerViewModel
) {
    val ink = if (state.darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val soft = if (state.darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val rule = if (state.darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule
    val fontFamily = AjandistFonts.forStyle(page.style)
    val livePoints = remember { mutableStateListOf<StrokePoint>() }

    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        val boxW = constraints.maxWidth.toFloat().coerceAtLeast(1f)
        val boxH = constraints.maxHeight.toFloat().coerceAtLeast(1f)

        // Paper background rulings (lines / grid / dots)
        Canvas(modifier = Modifier.fillMaxSize()) {
            val step = 30.dp.toPx()
            when (page.type) {
                "lines", "agenda" -> {
                    var y = step
                    while (y < size.height) {
                        drawLine(rule, Offset(0f, y), Offset(size.width, y), strokeWidth = 1f)
                        y += step
                    }
                }
                "grid" -> {
                    var y = step
                    while (y < size.height) {
                        drawLine(rule, Offset(0f, y), Offset(size.width, y), strokeWidth = 1f)
                        y += step
                    }
                    var x = step
                    while (x < size.width) {
                        drawLine(rule, Offset(x, 0f), Offset(x, size.height), strokeWidth = 1f)
                        x += step
                    }
                }
                "dots" -> {
                    var y = step
                    while (y < size.height) {
                        var x = step
                        while (x < size.width) {
                            drawCircle(rule, radius = 1.6.dp.toPx(), center = Offset(x, y))
                            x += step
                        }
                        y += step
                    }
                }
            }
        }

        // Editable notes text
        BasicTextField(
            value = page.text,
            onValueChange = vm::setPageText,
            enabled = !state.drawMode,
            textStyle = TextStyle(
                color = parseColorHex(page.inkHex, ink),
                fontFamily = fontFamily,
                fontSize = page.size.sp,
                lineHeight = (page.size * 1.45f).sp
            ),
            cursorBrush = SolidColor(AjandistColors.Foil),
            decorationBox = { inner ->
                Box(modifier = Modifier.fillMaxSize().padding(top = 8.dp)) {
                    if (page.text.isEmpty()) {
                        Text("Notlarını buraya yaz...", color = soft.copy(alpha = 0.55f), fontFamily = fontFamily, fontSize = page.size.sp)
                    }
                    inner()
                }
            },
            modifier = Modifier.fillMaxSize()
        )

        // Draggable Note Cards
        page.notes.forEach { card ->
            val cardBg = if (card.style == "kraft") Color(0xFFE7D3B1) else Color(0xFFFFF8DF)
            Column(
                modifier = Modifier
                    .offset { IntOffset((card.x * boxW * 0.55f).roundToInt(), (card.y * boxH * 0.6f).roundToInt()) }
                    .width(175.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(cardBg)
                    .border(1.dp, Color(0x33000000), RoundedCornerShape(8.dp))
                    .padding(10.dp)
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(modifier = Modifier.size(9.dp).clip(CircleShape).background(AjandistColors.Cloth))
                    Icon(
                        Icons.Rounded.Close,
                        contentDescription = "Sil",
                        tint = Color(0xFF5A4638),
                        modifier = Modifier.size(16.dp).clickable { vm.removeNoteCard(card.id) }
                    )
                }
                Spacer(Modifier.height(4.dp))
                BasicTextField(
                    value = card.text,
                    onValueChange = { vm.updateNoteCard(card.id, it) },
                    textStyle = TextStyle(color = Color(0xFF2C221A), fontFamily = AjandistFonts.Caveat, fontSize = 18.sp),
                    decorationBox = { inner ->
                        if (card.text.isEmpty()) Text("Not kartı...", color = Color(0x882C221A), fontFamily = AjandistFonts.Caveat, fontSize = 18.sp)
                        inner()
                    },
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }

        // Draggable Emoji Stickers
        page.stickers.forEach { st ->
            var dragX by remember(st.id, st.x) { mutableStateOf(st.x * boxW) }
            var dragY by remember(st.id, st.y) { mutableStateOf(st.y * boxH) }
            Box(
                modifier = Modifier
                    .offset { IntOffset((dragX - 24f).roundToInt(), (dragY - 24f).roundToInt()) }
                    .pointerInput(st.id, state.drawMode) {
                        if (!state.drawMode) {
                            detectDragGestures(
                                onDrag = { change, dragAmount ->
                                    change.consume()
                                    dragX = (dragX + dragAmount.x).coerceIn(24f, boxW - 24f)
                                    dragY = (dragY + dragAmount.y).coerceIn(24f, boxH - 24f)
                                },
                                onDragEnd = { vm.moveSticker(st.id, dragX / boxW, dragY / boxH) }
                            )
                        }
                    }
                    .clickable(enabled = !state.drawMode) { vm.removeSticker(st.id) }
            ) {
                Text(st.glyph, fontSize = 34.sp)
            }
        }

        // Vector Drawing Layer (saved strokes + live stroke)
        Canvas(
            modifier = Modifier
                .fillMaxSize()
                .then(
                    if (state.drawMode) {
                        Modifier.pointerInput(state.drawTool, state.penColorHex, state.penWidth) {
                            detectDragGestures(
                                onDragStart = { offset ->
                                    val nx = (offset.x / size.width).coerceIn(0f, 1f)
                                    val ny = (offset.y / size.height).coerceIn(0f, 1f)
                                    if (state.drawTool == DrawTool.ERASER) {
                                        vm.eraseNear(nx, ny)
                                    } else {
                                        livePoints.clear()
                                        livePoints.add(StrokePoint(nx, ny))
                                    }
                                },
                                onDrag = { change, _ ->
                                    change.consume()
                                    val nx = (change.position.x / size.width).coerceIn(0f, 1f)
                                    val ny = (change.position.y / size.height).coerceIn(0f, 1f)
                                    if (state.drawTool == DrawTool.ERASER) {
                                        vm.eraseNear(nx, ny)
                                    } else {
                                        livePoints.add(StrokePoint(nx, ny))
                                    }
                                },
                                onDragEnd = {
                                    if (state.drawTool != DrawTool.ERASER && livePoints.size >= 2) {
                                        vm.addStroke(
                                            StrokeData(
                                                colorHex = state.penColorHex,
                                                width = if (state.drawTool == DrawTool.HIGHLIGHTER) 18f else state.penWidth,
                                                highlighter = state.drawTool == DrawTool.HIGHLIGHTER,
                                                points = livePoints.toList()
                                            )
                                        )
                                    }
                                    livePoints.clear()
                                }
                            )
                        }
                    } else Modifier
                )
        ) {
            fun drawOne(points: List<StrokePoint>, color: Color, width: Float, highlighter: Boolean) {
                if (points.size < 2) return
                val path = Path().apply {
                    moveTo(points.first().x * size.width, points.first().y * size.height)
                    for (i in 1 until points.size) {
                        lineTo(points[i].x * size.width, points[i].y * size.height)
                    }
                }
                drawPath(
                    path = path,
                    color = if (highlighter) color.copy(alpha = 0.36f) else color,
                    style = Stroke(width = width, cap = StrokeCap.Round, join = StrokeJoin.Round)
                )
            }

            page.strokes.forEach { s ->
                drawOne(s.points, parseColorHex(s.colorHex, Color.Black), s.width, s.highlighter)
            }
            if (livePoints.size >= 2) {
                drawOne(
                    livePoints,
                    parseColorHex(state.penColorHex, Color.Black),
                    if (state.drawTool == DrawTool.HIGHLIGHTER) 18f else state.penWidth,
                    state.drawTool == DrawTool.HIGHLIGHTER
                )
            }
        }
    }
}
