package com.tatlinr.ajandist.ui.screens

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Redo
import androidx.compose.material.icons.automirrored.rounded.Undo
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Brush
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.EmojiEmotions
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.StickyNote2
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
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
import com.tatlinr.ajandist.data.STICKER_PACKS
import com.tatlinr.ajandist.data.StrokeData
import com.tatlinr.ajandist.data.StrokePoint
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import com.tatlinr.ajandist.ui.theme.parseColorHex
import com.tatlinr.ajandist.ui.theme.rememberAssetBitmap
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
    var swipeAccum by remember { mutableFloatStateOf(0f) }

    Column(modifier = Modifier.fillMaxSize()) {
        FormatToolbar(
            state = state,
            isTablet = isTablet,
            vm = vm,
            onOpenStickers = { showStickerDialog = true }
        )

        // Touch-swipeable + edge-tappable animated Book Area
        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = if (isTablet) 16.dp else 8.dp, vertical = 6.dp)
                .then(
                    if (!state.drawMode) {
                        Modifier.pointerInput(state.selectedDate) {
                            detectHorizontalDragGestures(
                                onDragStart = { swipeAccum = 0f },
                                onHorizontalDrag = { _, dragAmount -> swipeAccum += dragAmount },
                                onDragEnd = {
                                    if (swipeAccum < -75f) vm.stepDay(1)
                                    else if (swipeAccum > 75f) vm.stepDay(-1)
                                    swipeAccum = 0f
                                }
                            )
                        }
                    } else Modifier
                )
        ) {
            AnimatedContent(
                targetState = state.selectedDate,
                transitionSpec = {
                    val forward = targetState.isAfter(initialState)
                    val enter = slideInHorizontally { if (forward) it / 3 else -it / 3 } + fadeIn()
                    val exit = slideOutHorizontally { if (forward) -it / 3 else it / 3 } + fadeOut()
                    enter togetherWith exit
                },
                label = "pageTurn",
                modifier = Modifier.fillMaxSize()
            ) { date ->
                val shownPage = state.snapshot.pages[date.toString()] ?: DayPage()
                BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
                    val sheetW = constraints.maxWidth.toFloat().coerceAtLeast(1f)
                    val sheetH = constraints.maxHeight.toFloat().coerceAtLeast(1f)

                    if (isTablet) {
                        Row(modifier = Modifier.fillMaxSize()) {
                            PaperCard(
                                darkPage = state.darkPage,
                                modifier = Modifier.weight(1f).fillMaxHeight()
                            ) {
                                DayHeader(date, shownPage, state.darkPage)
                                AgendaContent(
                                    selectedDate = date,
                                    page = shownPage,
                                    darkPage = state.darkPage,
                                    onSlotChange = vm::setSlotText
                                )
                            }

                            SpiralDivider(modifier = Modifier.width(20.dp).fillMaxHeight())

                            PaperCard(
                                darkPage = state.darkPage,
                                modifier = Modifier.weight(1f).fillMaxHeight()
                            ) {
                                NotesAndCanvasContent(
                                    state = state,
                                    page = shownPage,
                                    vm = vm
                                )
                            }
                        }
                    } else {
                        PaperCard(
                            darkPage = state.darkPage,
                            modifier = Modifier.fillMaxSize()
                        ) {
                            DayHeader(date, shownPage, state.darkPage)
                            if (shownPage.type == "agenda") {
                                AgendaContent(
                                    selectedDate = date,
                                    page = shownPage,
                                    darkPage = state.darkPage,
                                    onSlotChange = vm::setSlotText
                                )
                            } else {
                                NotesAndCanvasContent(
                                    state = state,
                                    page = shownPage,
                                    vm = vm
                                )
                            }
                        }
                    }

                    // Full-page free-placement overlay: stickers & note cards can go ANYWHERE
                    // on the sheet (date header, hourly agenda, notes, margins, or across spread).
                    FullPageObjectsOverlay(
                        page = shownPage,
                        dateKey = date.toString(),
                        drawMode = state.drawMode,
                        sheetW = sheetW,
                        sheetH = sheetH,
                        vm = vm
                    )
                }
            }

            // Touch left/right page edge zones to turn days by tapping (disabled while drawing)
            if (!state.drawMode) {
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterStart)
                        .width(24.dp)
                        .fillMaxHeight(0.75f)
                        .clickable { vm.stepDay(-1) }
                )
                Box(
                    modifier = Modifier
                        .align(Alignment.CenterEnd)
                        .width(24.dp)
                        .fillMaxHeight(0.75f)
                        .clickable { vm.stepDay(1) }
                )
            }
        }
    }

    if (showStickerDialog) {
        StickerPickerDialog(
            onPickImageSticker = { assetPath ->
                vm.addImageSticker(assetPath)
                showStickerDialog = false
            },
            onPickEmoji = { emoji ->
                vm.addSticker(emoji)
                showStickerDialog = false
            },
            onPickNoteCard = { style ->
                vm.addNoteCard(style)
                showStickerDialog = false
            },
            onDismiss = { showStickerDialog = false }
        )
    }
}

@Composable
private fun StickerPickerDialog(
    onPickImageSticker: (String) -> Unit,
    onPickEmoji: (String) -> Unit,
    onPickNoteCard: (String) -> Unit,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    var tab by remember { mutableIntStateOf(0) } // 0 = Çıkartmalar, 1 = Emoji, 2 = Not Kartı
    var activePack by remember { mutableStateOf(STICKER_PACKS.first().id) }

    val allStickerFiles = remember {
        runCatching { context.assets.list("stickers")?.sorted() ?: emptyList() }.getOrElse { emptyList() }
    }
    val packFiles = remember(activePack, allStickerFiles) {
        allStickerFiles.filter { it.startsWith("$activePack-") }
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = AjandistColors.Raised,
        title = {
            TabRow(
                selectedTabIndex = tab,
                containerColor = Color.Transparent,
                contentColor = AjandistColors.Foil
            ) {
                Tab(selected = tab == 0, onClick = { tab = 0 }, text = { Text("Çıkartmalar", fontSize = 12.sp) })
                Tab(selected = tab == 1, onClick = { tab = 1 }, text = { Text("Emoji", fontSize = 12.sp) })
                Tab(selected = tab == 2, onClick = { tab = 2 }, text = { Text("Not Kartı", fontSize = 12.sp) })
            }
        },
        text = {
            when (tab) {
                0 -> {
                    Column(modifier = Modifier.fillMaxWidth().height(360.dp)) {
                        // Category chips for all 10 PNG packs
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(6.dp)
                        ) {
                            STICKER_PACKS.forEach { pack ->
                                FilterChip(
                                    selected = activePack == pack.id,
                                    onClick = { activePack = pack.id },
                                    label = { Text(pack.title, fontSize = 11.sp) },
                                    colors = FilterChipDefaults.filterChipColors(
                                        selectedContainerColor = AjandistColors.Foil.copy(alpha = 0.24f),
                                        selectedLabelColor = AjandistColors.Foil
                                    )
                                )
                            }
                        }
                        Spacer(Modifier.height(8.dp))
                        LazyVerticalGrid(
                            columns = GridCells.Fixed(4),
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                            modifier = Modifier.fillMaxSize()
                        ) {
                            items(packFiles, key = { it }) { file ->
                                val assetPath = "stickers/$file"
                                val bmp = rememberAssetBitmap(assetPath)
                                Box(
                                    modifier = Modifier
                                        .aspectRatio(1f)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(AjandistColors.Surface)
                                        .clickable { onPickImageSticker(assetPath) }
                                        .padding(6.dp),
                                    contentAlignment = Alignment.Center
                                ) {
                                    if (bmp != null) {
                                        Image(
                                            bitmap = bmp,
                                            contentDescription = file,
                                            contentScale = ContentScale.Fit,
                                            modifier = Modifier.fillMaxSize()
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
                1 -> {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        EMOJI_STICKERS.chunked(5).forEach { row ->
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceEvenly
                            ) {
                                row.forEach { emoji ->
                                    Box(
                                        modifier = Modifier
                                            .size(46.dp)
                                            .clip(RoundedCornerShape(10.dp))
                                            .background(AjandistColors.Surface)
                                            .clickable { onPickEmoji(emoji) },
                                        contentAlignment = Alignment.Center
                                    ) { Text(emoji, fontSize = 23.sp) }
                                }
                            }
                        }
                    }
                }
                else -> {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(vertical = 12.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(100.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFFFFF8DF))
                                .clickable { onPickNoteCard("lined") }
                                .padding(12.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text("Çizgili Kart", color = Color(0xFF2C221A), fontFamily = AjandistFonts.Caveat, fontSize = 20.sp)
                        }
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(100.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFFE7D3B1))
                                .clickable { onPickNoteCard("kraft") }
                                .padding(12.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            Text("Kraft Kart", color = Color(0xFF2C221A), fontFamily = AjandistFonts.Caveat, fontSize = 20.sp)
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text("Kapat") }
        }
    )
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

            FilterChip(
                selected = false,
                onClick = onOpenStickers,
                leadingIcon = { Icon(Icons.Rounded.EmojiEmotions, contentDescription = null, modifier = Modifier.size(16.dp)) },
                label = { Text("Çıkartmalar", fontSize = 12.sp) }
            )

            FilterChip(
                selected = false,
                onClick = {
                    if (!isTablet && page.type == "agenda") vm.setPageType("lines")
                    vm.setDrawMode(true)
                },
                leadingIcon = { Icon(Icons.Rounded.Brush, contentDescription = null, modifier = Modifier.size(16.dp)) },
                label = { Text("Çiz", fontSize = 12.sp) }
            )

            val currentStyleLabel = FONT_STYLES.firstOrNull { it.first == page.style }?.second ?: "Kitap"
            FilterChip(
                selected = false,
                onClick = {
                    val idx = FONT_STYLES.indexOfFirst { it.first == page.style }
                    vm.setFontStyle(FONT_STYLES[(idx + 1) % FONT_STYLES.size].first)
                },
                label = { Text("Yazı: $currentStyleLabel", fontSize = 12.sp) }
            )

            TextButton(onClick = { vm.stepFontSize(-1) }) { Text("A−", fontSize = 13.sp) }
            TextButton(onClick = { vm.stepFontSize(+1) }) { Text("A+", fontSize = 13.sp) }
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

    Box(modifier = Modifier.fillMaxSize()) {

        // Paper background rulings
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
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .padding(top = 8.dp)
                ) {
                    if (page.text.isEmpty()) {
                        Text("Notlarını buraya yaz...", color = soft.copy(alpha = 0.55f), fontFamily = fontFamily, fontSize = page.size.sp)
                    }
                    inner()
                }
            },
            modifier = Modifier.fillMaxSize()
        )

        // Vector Drawing Layer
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

@Composable
private fun FullPageObjectsOverlay(
    page: DayPage,
    dateKey: String,
    drawMode: Boolean,
    sheetW: Float,
    sheetH: Float,
    vm: PlannerViewModel
) {
    var selectedStickerId by remember(dateKey) { mutableStateOf<String?>(null) }

    // Draggable Note Cards anywhere on the page
    page.notes.forEach { card ->
        var cardX by remember(card.id, card.x) { mutableFloatStateOf(card.x * sheetW) }
        var cardY by remember(card.id, card.y) { mutableFloatStateOf(card.y * sheetH) }
        val cardBg = if (card.style == "kraft") Color(0xFFE7D3B1) else Color(0xFFFFF8DF)
        Column(
            modifier = Modifier
                .offset { IntOffset((cardX - 88f).roundToInt(), (cardY - 40f).roundToInt()) }
                .width(176.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(cardBg)
                .border(1.dp, Color(0x33000000), RoundedCornerShape(8.dp))
                .pointerInput(card.id, drawMode) {
                    if (!drawMode) {
                        detectDragGestures { change, dragAmount ->
                            change.consume()
                            cardX = (cardX + dragAmount.x).coerceIn(48f, sheetW - 48f)
                            cardY = (cardY + dragAmount.y).coerceIn(32f, sheetH - 32f)
                        }
                    }
                }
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

    // Draggable PNG & Emoji Stickers anywhere on the entire page (header, agenda, notes, corners!)
    page.stickers.forEach { st ->
        var dragX by remember(st.id, st.x) { mutableFloatStateOf(st.x * sheetW) }
        var dragY by remember(st.id, st.y) { mutableFloatStateOf(st.y * sheetH) }
        val isSelected = selectedStickerId == st.id
        val baseDp = if (st.assetPath.isNotEmpty()) 84f else 44f
        val sizeDp = (baseDp * st.scale).dp

        Column(
            horizontalAlignment = Alignment.CenterHorizontally,
            modifier = Modifier
                .offset { IntOffset((dragX - baseDp * st.scale * 0.5f).roundToInt(), (dragY - baseDp * st.scale * 0.5f).roundToInt()) }
                .pointerInput(st.id, drawMode) {
                    if (!drawMode) {
                        detectDragGestures(
                            onDrag = { change, dragAmount ->
                                change.consume()
                                dragX = (dragX + dragAmount.x).coerceIn(16f, sheetW - 16f)
                                dragY = (dragY + dragAmount.y).coerceIn(16f, sheetH - 16f)
                            },
                            onDragEnd = { vm.moveSticker(st.id, dragX / sheetW, dragY / sheetH) }
                        )
                    }
                }
        ) {
            if (isSelected && !drawMode) {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(14.dp))
                        .background(AjandistColors.Raised)
                        .border(1.dp, AjandistColors.BorderStrong, RoundedCornerShape(14.dp))
                        .padding(horizontal = 4.dp, vertical = 2.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Icon(
                        Icons.Rounded.Remove,
                        contentDescription = "Küçült",
                        tint = AjandistColors.Text,
                        modifier = Modifier.size(20.dp).clickable { vm.scaleSticker(st.id, -0.2f) }.padding(2.dp)
                    )
                    Icon(
                        Icons.Rounded.Add,
                        contentDescription = "Büyüt",
                        tint = AjandistColors.Text,
                        modifier = Modifier.size(20.dp).clickable { vm.scaleSticker(st.id, +0.2f) }.padding(2.dp)
                    )
                    Icon(
                        Icons.Rounded.Close,
                        contentDescription = "Sil",
                        tint = AjandistColors.Danger,
                        modifier = Modifier.size(20.dp).clickable {
                            selectedStickerId = null
                            vm.removeSticker(st.id)
                        }.padding(2.dp)
                    )
                }
                Spacer(Modifier.height(2.dp))
            }

            Box(
                modifier = Modifier
                    .size(sizeDp)
                    .clip(RoundedCornerShape(8.dp))
                    .then(
                        if (isSelected) Modifier.border(1.5.dp, AjandistColors.Foil, RoundedCornerShape(8.dp))
                        else Modifier
                    )
                    .clickable(enabled = !drawMode) {
                        selectedStickerId = if (isSelected) null else st.id
                    },
                contentAlignment = Alignment.Center
            ) {
                if (st.assetPath.isNotEmpty()) {
                    val bmp = rememberAssetBitmap(st.assetPath)
                    if (bmp != null) {
                        Image(
                            bitmap = bmp,
                            contentDescription = "Çıkartma",
                            contentScale = ContentScale.Fit,
                            modifier = Modifier.fillMaxSize()
                        )
                    }
                } else {
                    Text(st.glyph, fontSize = (32f * st.scale).sp)
                }
            }
        }
    }
}
