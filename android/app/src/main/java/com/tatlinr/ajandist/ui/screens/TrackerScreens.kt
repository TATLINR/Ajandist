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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tatlinr.ajandist.data.PlannerUiState
import com.tatlinr.ajandist.data.PlannerViewModel
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import com.tatlinr.ajandist.ui.theme.parseColorHex
import java.time.LocalDate
import java.time.YearMonth

private val TR_MONTHS = listOf(
    "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran",
    "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
)
private val HABIT_COLORS = listOf("#E58A9E", "#7FAE4F", "#5B84B1", "#D2A866", "#B48EAD", "#D9774A")

@Composable
fun YearlyLogScreen(state: PlannerUiState, vm: PlannerViewModel) {
    val paperBg = if (state.darkPage) AjandistColors.PaperDark else AjandistColors.PaperLight
    val paperInk = if (state.darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val paperSoft = if (state.darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val paperRule = if (state.darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(12.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(paperBg)
            .border(1.dp, paperRule, RoundedCornerShape(14.dp))
            .padding(16.dp)
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text(
            text = "Yıllık Takip · ${state.snapshot.cover.year}",
            color = paperInk,
            fontFamily = AjandistFonts.Playfair,
            fontSize = 24.sp,
            fontWeight = FontWeight.Bold
        )
        HorizontalDivider(color = paperRule)

        TR_MONTHS.forEachIndexed { idx, name ->
            val month = idx + 1
            val entry = state.snapshot.yearly[month]
            Column(modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)) {
                Text(name, color = AjandistColors.Cloth, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
                Spacer(Modifier.height(4.dp))
                BasicTextField(
                    value = entry?.text ?: "",
                    onValueChange = { vm.updateYearlyMonth(month, it) },
                    textStyle = TextStyle(color = paperInk, fontFamily = AjandistFonts.Playfair, fontSize = 15.sp),
                    cursorBrush = SolidColor(AjandistColors.Foil),
                    decorationBox = { inner ->
                        if ((entry?.text ?: "").isEmpty()) {
                            Text("Bu ay için önemli notlar...", color = paperSoft.copy(alpha = 0.55f), fontSize = 14.sp)
                        }
                        inner()
                    },
                    modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp)
                )
                HorizontalDivider(color = paperRule)
            }
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun HabitTrackerScreen(state: PlannerUiState, vm: PlannerViewModel) {
    val paperBg = if (state.darkPage) AjandistColors.PaperDark else AjandistColors.PaperLight
    val paperInk = if (state.darkPage) AjandistColors.PaperDarkInk else AjandistColors.PaperLightInk
    val paperSoft = if (state.darkPage) AjandistColors.PaperDarkSoft else AjandistColors.PaperLightSoft
    val paperRule = if (state.darkPage) AjandistColors.PaperDarkRule else AjandistColors.PaperLightRule

    var newHabitName by remember { mutableStateOf("") }
    var pickedColor by remember { mutableStateOf(HABIT_COLORS.first()) }
    val ym = YearMonth.of(state.selectedDate.year, state.selectedDate.monthValue)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(12.dp)
            .clip(RoundedCornerShape(14.dp))
            .background(paperBg)
            .border(1.dp, paperRule, RoundedCornerShape(14.dp))
            .padding(16.dp)
            .verticalScroll(rememberScrollState()),
        verticalArrangement = Arrangement.spacedBy(14.dp)
    ) {
        Text(
            text = "Alışkanlık Takibi · ${TR_MONTHS[ym.monthValue - 1]} ${ym.year}",
            color = paperInk,
            fontFamily = AjandistFonts.Playfair,
            fontSize = 22.sp,
            fontWeight = FontWeight.Bold
        )
        HorizontalDivider(color = paperRule)

        state.snapshot.habits.forEach { habit ->
            val hColor = parseColorHex(habit.colorHex, AjandistColors.Foil)
            val monthPrefix = "%04d-%02d-".format(ym.year, ym.monthValue)
            val doneCount = habit.doneDays.count { it.startsWith(monthPrefix) }
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.SpaceBetween
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(modifier = Modifier.size(10.dp).clip(CircleShape).background(hColor))
                        Text(habit.name, color = paperInk, fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
                        Text("$doneCount / ${ym.lengthOfMonth()}", color = paperSoft, fontSize = 12.sp)
                    }
                    IconButton(onClick = { vm.removeHabit(habit.id) }, modifier = Modifier.size(28.dp)) {
                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Sil", tint = paperSoft, modifier = Modifier.size(16.dp))
                    }
                }
                FlowRow(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp)
                ) {
                    for (day in 1..ym.lengthOfMonth()) {
                        val iso = LocalDate.of(ym.year, ym.monthValue, day).toString()
                        val checked = iso in habit.doneDays
                        Box(
                            modifier = Modifier
                                .size(28.dp)
                                .clip(RoundedCornerShape(6.dp))
                                .background(if (checked) hColor else paperRule)
                                .clickable { vm.toggleHabitDay(habit.id, iso) },
                            contentAlignment = Alignment.Center
                        ) {
                            Text(
                                text = day.toString(),
                                color = if (checked) Color.White else paperSoft,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Medium
                            )
                        }
                    }
                }
            }
            HorizontalDivider(color = paperRule)
        }

        // Add habit row
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            HABIT_COLORS.forEach { hex ->
                Box(
                    modifier = Modifier
                        .size(22.dp)
                        .clip(CircleShape)
                        .background(parseColorHex(hex, AjandistColors.Foil))
                        .border(if (pickedColor == hex) 2.dp else 0.dp, paperInk, CircleShape)
                        .clickable { pickedColor = hex }
                )
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = newHabitName,
                onValueChange = { newHabitName = it },
                placeholder = { Text("Yeni alışkanlık...") },
                singleLine = true,
                modifier = Modifier.weight(1f)
            )
            Button(
                onClick = {
                    vm.addHabit(newHabitName, pickedColor)
                    newHabitName = ""
                },
                colors = ButtonDefaults.buttonColors(containerColor = AjandistColors.Cloth, contentColor = Color.White)
            ) {
                Icon(Icons.Rounded.Add, contentDescription = "Ekle")
            }
        }
    }
}

@Composable
fun RemindersDialog(
    state: PlannerUiState,
    vm: PlannerViewModel,
    onDismiss: () -> Unit
) {
    var title by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = AjandistColors.Raised,
        title = { Text("Hatırlatıcılar", color = AjandistColors.Text) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedTextField(
                    value = title,
                    onValueChange = { title = it },
                    placeholder = { Text("Hatırlatıcı başlığı...") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    TextButton(onClick = { vm.addReminder(title, 60); title = "" }) { Text("+1 saat") }
                    TextButton(onClick = { vm.addReminder(title, 240); title = "" }) { Text("Bu akşam") }
                    TextButton(onClick = { vm.addReminder(title, 1440); title = "" }) { Text("Yarın") }
                }
                HorizontalDivider(color = AjandistColors.Border)
                if (state.snapshot.reminders.isEmpty()) {
                    Text("Henüz hatırlatıcı yok.", color = AjandistColors.TextMuted, fontSize = 13.sp)
                } else {
                    state.snapshot.reminders.forEach { r ->
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(r.title, color = AjandistColors.Text, fontSize = 14.sp)
                                Text(r.whenText, color = AjandistColors.TextMuted, fontSize = 11.sp)
                            }
                            IconButton(onClick = { vm.removeReminder(r.id) }, modifier = Modifier.size(28.dp)) {
                                Icon(Icons.Rounded.DeleteOutline, contentDescription = "Sil", tint = AjandistColors.Danger, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Kapat") } }
    )
}

@Composable
fun SearchDialog(
    vm: PlannerViewModel,
    onSelectDate: (LocalDate) -> Unit,
    onDismiss: () -> Unit
) {
    var query by remember { mutableStateOf("") }
    val results = remember(query) { vm.searchDays(query) }
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = AjandistColors.Raised,
        title = { Text("Ajandada Ara", color = AjandistColors.Text) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    placeholder = { Text("Not, saat veya iş ara...") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                results.take(8).forEach { (date, snippet) ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(8.dp))
                            .background(AjandistColors.Surface)
                            .clickable {
                                onSelectDate(date)
                                onDismiss()
                            }
                            .padding(10.dp)
                    ) {
                        Text(date.toString(), color = AjandistColors.Foil, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                        Text(snippet, color = AjandistColors.Text, fontSize = 13.sp)
                    }
                }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text("Kapat") } }
    )
}
