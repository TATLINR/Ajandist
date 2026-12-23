package com.tatlinr.ajandist.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tatlinr.ajandist.data.DEFAULT_LABELS
import com.tatlinr.ajandist.data.PlannerUiState
import com.tatlinr.ajandist.data.PlannerViewModel
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import com.tatlinr.ajandist.ui.theme.parseColorHex
import java.time.LocalDate
import java.time.YearMonth

private val WEEKDAYS_TR = listOf("Pt", "Sa", "Ça", "Pe", "Cu", "Ct", "Pa")
private val MONTHS_TR = listOf(
    "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
    "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
)

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun SidebarDrawerContent(
    state: PlannerUiState,
    vm: PlannerViewModel,
    onCloseDrawer: () -> Unit
) {
    var shownMonth by remember(state.selectedDate) {
        mutableStateOf(YearMonth.of(state.selectedDate.year, state.selectedDate.monthValue))
    }
    var newTodo by remember { mutableStateOf("") }
    var newNotebook by remember { mutableStateOf("") }
    var showAddNotebook by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .width(304.dp)
            .fillMaxHeight()
            .background(AjandistColors.Sunk)
            .padding(16.dp)
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        // Notebooks selector
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(
                text = state.activeNotebookName,
                color = AjandistColors.Text,
                fontFamily = AjandistFonts.Playfair,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold
            )
            IconButton(onClick = { showAddNotebook = !showAddNotebook }, modifier = Modifier.size(32.dp)) {
                Icon(Icons.Rounded.Add, contentDescription = "Yeni ajanda", tint = AjandistColors.Foil)
            }
        }

        if (state.notebooks.size > 1) {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                state.notebooks.forEach { nb ->
                    FilterChip(
                        selected = nb.id == state.activeNotebookId,
                        onClick = {
                            vm.selectNotebook(nb.id)
                            onCloseDrawer()
                        },
                        label = { Text(nb.name, fontSize = 12.sp) }
                    )
                }
            }
        }

        if (showAddNotebook) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                OutlinedTextField(
                    value = newNotebook,
                    onValueChange = { newNotebook = it },
                    placeholder = { Text("Ajanda adı") },
                    singleLine = true,
                    modifier = Modifier.weight(1f)
                )
                TextButton(onClick = {
                    vm.createNotebook(newNotebook)
                    newNotebook = ""
                    showAddNotebook = false
                    onCloseDrawer()
                }) { Text("Ekle") }
            }
        }

        HorizontalDivider(color = AjandistColors.Border)

        // Mini Calendar
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(
                text = "${MONTHS_TR[shownMonth.monthValue - 1]} ${shownMonth.year}",
                color = AjandistColors.Text,
                fontWeight = FontWeight.SemiBold,
                fontSize = 14.sp
            )
            Row {
                val coverYear = state.snapshot.cover.year
                IconButton(
                    onClick = { if (shownMonth.monthValue > 1) shownMonth = shownMonth.minusMonths(1) },
                    enabled = shownMonth.monthValue > 1,
                    modifier = Modifier.size(28.dp)
                ) {
                    Icon(
                        Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
                        contentDescription = "Önceki ay",
                        tint = if (shownMonth.monthValue > 1) AjandistColors.TextMuted else AjandistColors.TextFaint
                    )
                }
                IconButton(
                    onClick = { if (shownMonth.monthValue < 12) shownMonth = shownMonth.plusMonths(1) },
                    enabled = shownMonth.monthValue < 12,
                    modifier = Modifier.size(28.dp)
                ) {
                    Icon(
                        Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                        contentDescription = "Sonraki ay",
                        tint = if (shownMonth.monthValue < 12) AjandistColors.TextMuted else AjandistColors.TextFaint
                    )
                }
            }
        }

        Row(modifier = Modifier.fillMaxWidth()) {
            WEEKDAYS_TR.forEach { wd ->
                Box(modifier = Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    Text(wd, color = AjandistColors.TextMuted, fontSize = 11.sp)
                }
            }
        }

        val firstDayOfWeek = shownMonth.atDay(1).dayOfWeek.value - 1 // 0 = Mon
        val totalDays = shownMonth.lengthOfMonth()
        val cells = (0 until firstDayOfWeek).map { null } + (1..totalDays).toList()

        cells.chunked(7).forEach { week ->
            Row(modifier = Modifier.fillMaxWidth()) {
                for (i in 0 until 7) {
                    val day = week.getOrNull(i)
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .aspectRatio(1f)
                            .padding(2.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        if (day != null) {
                            val d = LocalDate.of(shownMonth.year, shownMonth.monthValue, day)
                            val isSelected = d == state.selectedDate
                            val hasData = state.snapshot.pages[d.toString()]?.let {
                                it.text.isNotBlank() || it.slots.isNotEmpty() || it.todos.isNotEmpty()
                            } ?: false
                            Column(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (isSelected) AjandistColors.Foil else Color.Transparent)
                                    .clickable {
                                        vm.selectDate(d)
                                        onCloseDrawer()
                                    }
                                    .padding(4.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(
                                    text = day.toString(),
                                    color = if (isSelected) Color(0xFF1A1510) else AjandistColors.Text,
                                    fontSize = 12.sp,
                                    fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal
                                )
                                if (hasData && !isSelected) {
                                    Box(modifier = Modifier.size(4.dp).clip(CircleShape).background(AjandistColors.Foil))
                                }
                            }
                        }
                    }
                }
            }
        }

        HorizontalDivider(color = AjandistColors.Border)

        // Day's To-Dos
        val todos = state.currentPage.todos
        val doneCount = todos.count { it.done }
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text("Günün işleri", color = AjandistColors.Text, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
            if (todos.isNotEmpty()) {
                Text("$doneCount / ${todos.size}", color = AjandistColors.TextMuted, fontSize = 12.sp)
            }
        }

        todos.forEach { item ->
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Checkbox(
                    checked = item.done,
                    onCheckedChange = { vm.toggleTodo(item.id) },
                    colors = CheckboxDefaults.colors(checkedColor = AjandistColors.Foil),
                    modifier = Modifier.size(28.dp)
                )
                Spacer(Modifier.width(6.dp))
                Text(
                    text = if (item.carried) "→ ${item.text}" else item.text,
                    color = if (item.done || item.carried) AjandistColors.TextMuted else AjandistColors.Text,
                    textDecoration = if (item.done) TextDecoration.LineThrough else TextDecoration.None,
                    fontSize = 13.sp,
                    modifier = Modifier.weight(1f)
                )
                Icon(
                    Icons.Rounded.Close,
                    contentDescription = "Sil",
                    tint = AjandistColors.TextFaint,
                    modifier = Modifier.size(16.dp).clickable { vm.removeTodo(item.id) }
                )
            }
        }

        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            OutlinedTextField(
                value = newTodo,
                onValueChange = { newTodo = it },
                placeholder = { Text("İş ekle...") },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            IconButton(onClick = {
                vm.addTodo(newTodo)
                newTodo = ""
            }) {
                Icon(Icons.Rounded.Add, contentDescription = "Ekle", tint = AjandistColors.Foil)
            }
        }

        val unfinished = todos.count { !it.done && !it.carried }
        if (unfinished > 0) {
            TextButton(onClick = vm::carryUnfinishedToTomorrow) {
                Text("Bitmeyenleri yarına aktar ($unfinished)", fontSize = 12.sp, color = AjandistColors.Foil)
            }
        }

        HorizontalDivider(color = AjandistColors.Border)

        // Labels
        Text("Etiketler", color = AjandistColors.Text, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
        FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
            DEFAULT_LABELS.forEach { def ->
                val active = def.id in state.currentPage.labels
                val c = parseColorHex(def.colorHex, AjandistColors.Foil)
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(14.dp))
                        .background(if (active) c.copy(alpha = 0.24f) else AjandistColors.Surface)
                        .border(1.dp, if (active) c else AjandistColors.Border, RoundedCornerShape(14.dp))
                        .clickable { vm.toggleLabel(def.id) }
                        .padding(horizontal = 10.dp, vertical = 5.dp)
                ) {
                    Text(def.title, color = if (active) c else AjandistColors.TextMuted, fontSize = 12.sp)
                }
            }
        }

        HorizontalDivider(color = AjandistColors.Border)

        // Dark Paper toggle
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Icon(Icons.Rounded.DarkMode, contentDescription = null, tint = AjandistColors.Foil, modifier = Modifier.size(18.dp))
                Text("Koyu sayfa", color = AjandistColors.Text, fontSize = 14.sp)
            }
            Switch(checked = state.darkPage, onCheckedChange = { vm.toggleDarkPage() })
        }
    }
}
