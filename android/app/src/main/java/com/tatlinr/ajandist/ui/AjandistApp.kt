package com.tatlinr.ajandist.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CheckCircleOutline
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Today
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Badge
import androidx.compose.material3.BadgedBox
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.tatlinr.ajandist.data.AppSection
import com.tatlinr.ajandist.data.PlannerViewModel
import com.tatlinr.ajandist.ui.screens.CoverScreen
import com.tatlinr.ajandist.ui.screens.DailyPlannerScreen
import com.tatlinr.ajandist.ui.screens.HabitTrackerScreen
import com.tatlinr.ajandist.ui.screens.RemindersDialog
import com.tatlinr.ajandist.ui.screens.SearchDialog
import com.tatlinr.ajandist.ui.screens.SidebarDrawerContent
import com.tatlinr.ajandist.ui.screens.YearlyLogScreen
import com.tatlinr.ajandist.ui.theme.AjandistColors
import com.tatlinr.ajandist.ui.theme.AjandistFonts
import kotlinx.coroutines.launch
import java.time.format.DateTimeFormatter
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun AjandistApp(vm: PlannerViewModel) {
    val state by vm.state.collectAsState()
    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()
    val snackbarHostState = remember { SnackbarHostState() }

    var showReminders by remember { mutableStateOf(false) }
    var showSearch by remember { mutableStateOf(false) }

    LaunchedEffect(state.statusMessage) {
        val msg = state.statusMessage ?: return@LaunchedEffect
        snackbarHostState.showSnackbar(msg)
        vm.clearStatus()
    }

    val dateFormatter = remember { DateTimeFormatter.ofPattern("d MMM yyyy", Locale("tr", "TR")) }
    val titleText = when (state.section) {
        AppSection.COVER -> "Kapak · ${state.snapshot.cover.year}"
        AppSection.YEARLY -> "Yıllık · ${state.snapshot.cover.year}"
        AppSection.HABITS -> "Alışkanlıklar"
        AppSection.DAILY -> state.selectedDate.format(dateFormatter)
    }

    ModalNavigationDrawer(
        drawerState = drawerState,
        drawerContent = {
            SidebarDrawerContent(
                state = state,
                vm = vm,
                onCloseDrawer = { scope.launch { drawerState.close() } }
            )
        }
    ) {
        BoxWithConstraints(modifier = Modifier.fillMaxSize().background(AjandistColors.Bg)) {
            val isTablet = maxWidth >= 680.dp
            // A phone on its side has no height to spare for a bottom bar.
            val navOnTop = isTablet || (maxHeight < 480.dp && maxWidth >= 560.dp)
            val narrow = maxWidth < 360.dp

            Scaffold(
                containerColor = AjandistColors.Bg,
                snackbarHost = { SnackbarHost(snackbarHostState) },
                topBar = {
                    TopAppBar(
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = AjandistColors.Sunk,
                            titleContentColor = AjandistColors.Text
                        ),
                        navigationIcon = {
                            IconButton(onClick = { scope.launch { drawerState.open() } }) {
                                Icon(Icons.Rounded.Menu, contentDescription = "Menü", tint = AjandistColors.Text)
                            }
                        },
                        title = {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                                if (state.section == AppSection.DAILY) {
                                    IconButton(onClick = { vm.stepDay(-1) }, modifier = Modifier.size(32.dp)) {
                                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowLeft, contentDescription = "Önceki gün", tint = AjandistColors.TextMuted)
                                    }
                                }
                                Text(
                                    text = titleText,
                                    fontFamily = AjandistFonts.Playfair,
                                    fontSize = 18.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                if (state.section == AppSection.DAILY) {
                                    IconButton(onClick = { vm.stepDay(1) }, modifier = Modifier.size(32.dp)) {
                                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = "Sonraki gün", tint = AjandistColors.TextMuted)
                                    }
                                }
                            }
                        },
                        actions = {
                            if (navOnTop) {
                                TextButton(onClick = vm::goToday) { Text("Bugün", color = AjandistColors.Foil) }
                                TextButton(onClick = { vm.selectSection(AppSection.YEARLY) }) { Text("Yıllık") }
                                TextButton(onClick = { vm.selectSection(AppSection.HABITS) }) { Text("Alışkanlık") }
                                TextButton(onClick = { vm.selectSection(AppSection.COVER) }) { Text("Kapak") }
                            }
                            IconButton(onClick = { showSearch = true }) {
                                Icon(Icons.Rounded.Search, contentDescription = "Ara", tint = AjandistColors.Text)
                            }
                            // Also in the menu; on narrow screens the date needs the room.
                            if (!narrow) {
                                IconButton(onClick = vm::toggleDarkPage) {
                                    Icon(
                                        Icons.Rounded.DarkMode,
                                        contentDescription = "Koyu kâğıt",
                                        tint = if (state.darkPage) AjandistColors.Foil else AjandistColors.TextMuted
                                    )
                                }
                            }
                            IconButton(onClick = { showReminders = true }) {
                                BadgedBox(
                                    badge = {
                                        if (state.activeRemindersCount > 0) {
                                            Badge { Text(state.activeRemindersCount.toString()) }
                                        }
                                    }
                                ) {
                                    Icon(Icons.Rounded.Notifications, contentDescription = "Hatırlatıcılar", tint = AjandistColors.Text)
                                }
                            }
                        }
                    )
                },
                bottomBar = {
                    if (!navOnTop) {
                        val itemColors = NavigationBarItemDefaults.colors(
                            selectedIconColor = AjandistColors.Foil,
                            selectedTextColor = AjandistColors.Foil,
                            indicatorColor = AjandistColors.Foil.copy(alpha = 0.18f)
                        )
                        NavigationBar(
                            containerColor = AjandistColors.Sunk,
                            tonalElevation = 0.dp
                        ) {
                            NavigationBarItem(
                                colors = itemColors,
                                selected = state.section == AppSection.DAILY,
                                onClick = { vm.selectSection(AppSection.DAILY) },
                                icon = { Icon(Icons.Rounded.Today, contentDescription = "Gün") },
                                label = { Text("Gün", fontSize = 11.sp) }
                            )
                            NavigationBarItem(
                                colors = itemColors,
                                selected = state.section == AppSection.YEARLY,
                                onClick = { vm.selectSection(AppSection.YEARLY) },
                                icon = { Icon(Icons.Rounded.CalendarMonth, contentDescription = "Yıllık") },
                                label = { Text("Yıllık", fontSize = 11.sp) }
                            )
                            NavigationBarItem(
                                colors = itemColors,
                                selected = state.section == AppSection.HABITS,
                                onClick = { vm.selectSection(AppSection.HABITS) },
                                icon = { Icon(Icons.Rounded.CheckCircleOutline, contentDescription = "Alışkanlık") },
                                label = { Text("Alışkanlık", fontSize = 11.sp) }
                            )
                            NavigationBarItem(
                                colors = itemColors,
                                selected = state.section == AppSection.COVER,
                                onClick = { vm.selectSection(AppSection.COVER) },
                                icon = { Icon(Icons.AutoMirrored.Rounded.MenuBook, contentDescription = "Kapak") },
                                label = { Text("Kapak", fontSize = 11.sp) }
                            )
                        }
                    }
                }
            ) { innerPadding ->
                Box(modifier = Modifier.fillMaxSize().padding(innerPadding)) {
                    // The new page fades in over the old one, which stays put: no dark gap in between.
                    AnimatedContent(
                        targetState = state.section,
                        transitionSpec = { fadeIn(tween(180)) togetherWith fadeOut(tween(1, delayMillis = 180)) },
                        label = "section"
                    ) { section ->
                        when (section) {
                            AppSection.COVER -> CoverScreen(
                                cover = state.snapshot.cover,
                                darkPage = state.darkPage,
                                isTablet = isTablet,
                                onUpdateCover = vm::updateCover,
                                onSelectDesign = vm::selectCoverDesign,
                                onOpenDaily = vm::openPlanner,
                                onOpenYearly = { vm.selectSection(AppSection.YEARLY) }
                            )
                            AppSection.DAILY -> DailyPlannerScreen(
                                state = state,
                                isTablet = isTablet,
                                vm = vm
                            )
                            AppSection.YEARLY -> YearlyLogScreen(state = state, vm = vm)
                            AppSection.HABITS -> HabitTrackerScreen(state = state, vm = vm)
                        }
                    }
                }
            }
        }
    }

    if (showReminders) {
        RemindersDialog(state = state, vm = vm, onDismiss = { showReminders = false })
    }
    if (showSearch) {
        SearchDialog(vm = vm, onSelectDate = vm::selectDate, onDismiss = { showSearch = false })
    }
    if (state.showYearEndPrompt) {
        val curYear = state.snapshot.cover.year
        val nextYear = curYear + 1
        val existing = remember(state.activeNotebookId) { vm.nextYearNotebook() }
        AlertDialog(
            onDismissRequest = vm::dismissYearEndPrompt,
            containerColor = AjandistColors.Raised,
            title = {
                Text(
                    text = "$curYear Ajandası Sona Erdi",
                    color = AjandistColors.Text,
                    fontFamily = AjandistFonts.Playfair,
                    fontWeight = FontWeight.Bold
                )
            },
            text = {
                Text(
                    text = "Her ajanda yalnızca kendi yılını (1 Ocak – 31 Aralık $curYear) kapsar. " +
                        if (existing != null) "$nextYear ajandan hazır." else "$nextYear yılına devam etmek için yeni bir ajanda oluşturmalısın.",
                    color = AjandistColors.TextBody,
                    fontSize = 14.sp
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        if (existing != null) vm.selectNotebook(existing.id)
                        else vm.createNotebook("Ajandam $nextYear", nextYear)
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = AjandistColors.Cloth,
                        contentColor = AjandistColors.PaperLight
                    )
                ) {
                    Text(if (existing != null) "$nextYear Ajandasını Aç" else "$nextYear Ajandası Oluştur")
                }
            },
            dismissButton = {
                TextButton(onClick = vm::dismissYearEndPrompt) {
                    Text("Kapat")
                }
            }
        )
    }
}
