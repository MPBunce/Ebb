package com.mpbunce.ebb.ui

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.TextButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.ebb.AppInfo
import com.mpbunce.ebb.EbbViewModel
import com.mpbunce.ebb.Screen
import com.mpbunce.ebb.core.*
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

/** "21:33", or "9:33 pm" in the 12-hour clock. */
private fun clockText(now: LocalDateTime, h24: Boolean): String =
    now.format(DateTimeFormatter.ofPattern(if (h24) "HH:mm" else "h:mm a", Locale.getDefault())).lowercase()

private val pageNames = listOf("apps", "today", "time")

/** Three pages, swiping right to left: your apps (home, where it opens), habits and to-dos, then time. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun HomeScreen(vm: EbbViewModel) {
    val rev = vm.rev
    val pager = rememberPagerState(initialPage = 0)
    val scope = rememberCoroutineScope()
    LaunchedEffect(vm.homeTick) { if (vm.homeTick > 0) pager.animateScrollToPage(0) }
    BackHandler(enabled = pager.currentPage != 0) { scope.launch { pager.animateScrollToPage(0) } }
    var now by remember { mutableStateOf(LocalDateTime.now()) }
    LaunchedEffect(Unit) { while (true) { now = LocalDateTime.now(); delay(10_000) } }

    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding()) {
        StatusLine(pager.currentPage, now, vm.clock24, Modifier.padding(horizontal = 20.dp)) { p -> scope.launch { pager.animateScrollToPage(p) } }
        HorizontalPager(pageCount = 3, state = pager, modifier = Modifier.weight(1f)) { page ->
            when (page) {
                0 -> AppsPage(vm, now.toLocalDate())
                1 -> TodayPage(vm, now.toLocalDate())
                else -> TimePage(vm, now)
            }
        }
    }
    if (rev < 0) Text("")
}

/** `[apps]  today  time` and the clock, like a bar at the top of a tiling desktop. */
@Composable
private fun StatusLine(page: Int, now: LocalDateTime, h24: Boolean, modifier: Modifier, go: (Int) -> Unit) {
    val mu = MaterialTheme.colorScheme.onSurfaceVariant
    val ac = MaterialTheme.colorScheme.primary
    Column(modifier) {
        Row(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            // Equal padding both sides of each tab, so the tap highlight is even; the row is shifted back so the text still lines up with the margin.
            Row(Modifier.offset(x = (-8).dp)) {
                pageNames.forEachIndexed { i, n ->
                    Text(if (i == page) "[$n]" else n, Modifier.clip(RoundedCornerShape(6.dp)).clickable { go(i) }.padding(horizontal = 8.dp, vertical = 5.dp),
                        color = if (i == page) ac else mu, fontSize = 13.sp)
                }
            }
            Spacer(Modifier.weight(1f))
            Text(clockText(now, h24), color = mu, fontSize = 13.sp)
        }
        Box(Modifier.fillMaxWidth().height(1.dp).background(MaterialTheme.colorScheme.surfaceVariant))
    }
}

// ---- Apps (home) ----

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun AppsPage(vm: EbbViewModel, today: LocalDate) {
    val mu = MaterialTheme.colorScheme.onSurfaceVariant
    var arranging by remember { mutableStateOf<String?>(null) }
    @Suppress("UNUSED_VARIABLE") val rev = vm.rev // redraw when the pinned list changes
    Column(
        Modifier.fillMaxSize().padding(horizontal = 20.dp)
            // Hold anywhere on the page for settings.
            .pointerInput(Unit) { detectTapGestures(onLongPress = { vm.screen = Screen.Settings }) }
            // Swipe up for the launcher. Watches the drag without taking it, so the pinned list can still scroll.
            .pointerInput(Unit) {
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
                    var dx = 0f; var dy = 0f; var fired = false
                    while (true) {
                        val change = awaitPointerEvent(PointerEventPass.Initial).changes.firstOrNull { it.id == down.id } ?: break
                        if (!change.pressed) break
                        val d = change.positionChange(); dx += d.x; dy += d.y
                        if (!fired && dy < -140f && Math.abs(dy) > 2 * Math.abs(dx)) { fired = true; vm.pickingPin = false; vm.screen = Screen.Launcher }
                    }
                }
            },
    ) {
        Text(today.format(DateTimeFormatter.ofPattern("EEE d MMM", Locale.getDefault())).lowercase() + "  ·  ${(TimeProgress.year(today) * 100).toInt()}% of ${today.year}",
            Modifier.padding(top = 14.dp), color = mu, fontSize = 12.sp)
        Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.BottomStart) {
            val pinned = vm.pinned.mapNotNull { vm.app(it) }
            if (pinned.isEmpty()) Text("no pinned apps yet.\nadd some in settings › home screen.", color = mu, fontSize = 13.sp, lineHeight = 20.sp)
            Column(Modifier.verticalScroll(rememberScrollState(), reverseScrolling = true)) {
                pinned.forEach { a ->
                    Text(a.label.lowercase(), Modifier.fillMaxWidth().combinedClickable(onClick = { vm.launch(a) }, onLongClick = { arranging = a.pkg }).padding(vertical = 7.dp), fontSize = 24.sp, fontWeight = FontWeight.Light)
                }
            }
        }
        Prompt("search apps", Modifier.padding(top = 14.dp)) { vm.pickingPin = false; vm.screen = Screen.Launcher }
        arranging?.let { pkg ->
            val a = vm.app(pkg); val idx = vm.pinned.indexOf(pkg)
            if (a == null || idx < 0) arranging = null
            else androidx.compose.material3.AlertDialog(onDismissRequest = { arranging = null }, confirmButton = {}, title = { Text(a.label.lowercase()) }, text = {
                Column {
                    if (idx > 0) TextAction("move up", { vm.movePinned(pkg, -1) })
                    if (idx < vm.pinned.size - 1) TextAction("move down", { vm.movePinned(pkg, 1) })
                    TextAction(if (pkg in vm.mindful) "remove mindful pause" else "add a mindful pause", { vm.toggleMindful(pkg) })
                    TextAction("unpin from home", { vm.togglePinned(pkg); arranging = null })
                }
            })
        }
        Text("swipe up: all apps  ·  hold: settings", Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 10.dp), color = mu, fontSize = 12.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
    }
}

@Composable
private fun Prompt(text: String, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Row(modifier.fillMaxWidth().clip(RoundedCornerShape(6.dp)).border(1.dp, MaterialTheme.colorScheme.onSurfaceVariant, RoundedCornerShape(6.dp)).clickable(onClick = onClick).padding(horizontal = 12.dp, vertical = 12.dp)) {
        Text("›", color = MaterialTheme.colorScheme.primary, fontSize = 14.sp)
        Text("  $text", color = MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 14.sp)
    }
}

// ---- Time ----

@Composable
private fun TimePage(vm: EbbViewModel, now: LocalDateTime) {
    val today = now.toLocalDate()
    val mu = MaterialTheme.colorScheme.onSurfaceVariant
    val ac = MaterialTheme.colorScheme.primary
    val dim = MaterialTheme.colorScheme.surfaceVariant
    val week = weekOfYear(today)
    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp).verticalScroll(rememberScrollState())) {
        Text(today.format(DateTimeFormatter.ofPattern("EEE d MMM", Locale.getDefault())).lowercase(), Modifier.padding(top = 14.dp), color = mu, fontSize = 12.sp)
        Text(now.format(DateTimeFormatter.ofPattern(if (vm.clock24) "HH:mm" else "h:mm")),
            Modifier.padding(top = 10.dp), fontSize = 84.sp, fontWeight = FontWeight.Light, letterSpacing = (-3).sp, maxLines = 1, softWrap = false)
        if (!vm.clock24) Text(now.format(DateTimeFormatter.ofPattern("a", Locale.getDefault())).lowercase(), Modifier.padding(top = 6.dp), color = mu, fontSize = 14.sp)

        Text("${today.year}  ·  week $week of 52", Modifier.padding(top = 30.dp, bottom = 12.dp), color = mu, fontSize = 12.sp)
        for (r in 0 until 4) {
            Row(Modifier.fillMaxWidth()) {
                for (c in 0 until 13) {
                    val i = r * 13 + c + 1
                    Box(Modifier.weight(1f).aspectRatio(1f).padding(3.dp).clip(CircleShape).then(
                        when {
                            i < week -> Modifier.background(ac)
                            i == week -> Modifier.border(1.5.dp, ac, CircleShape)
                            else -> Modifier.background(dim)
                        },
                    ))
                }
            }
        }

        val life = vm.life
        Row(Modifier.fillMaxWidth().padding(top = 30.dp), verticalAlignment = Alignment.Bottom) {
            Text("life", color = mu, fontSize = 12.sp, modifier = Modifier.weight(1f))
            if (life != null) Text("${(life.fraction(today) * 100).toInt()}%", fontSize = 22.sp, fontWeight = FontWeight.Light)
        }
        Spacer(Modifier.height(8.dp))
        if (life != null) {
            Bar(life.fraction(today))
            val unit = vm.lifeUnit
            val remaining = vm.lifeRemaining
            val amount = unit.format(life.amount(unit, remaining, today))
            Row(Modifier.padding(top = 10.dp), verticalAlignment = Alignment.Bottom) {
                Text(amount, fontSize = 26.sp, fontWeight = FontWeight.Light)
                Text(" ${unit.label} " + when {
                    remaining && life.isInExtraTime(today) -> "past the average"
                    remaining -> "left"
                    else -> "lived"
                }, Modifier.padding(bottom = 4.dp), color = mu, fontSize = 12.sp)
            }
            Spacer(Modifier.height(4.dp))
            TextChoice(LifeUnit.values().toList(), unit, { it.label }, { vm.saveLifeUnit(it) })
            TextChoice(listOf(true, false), remaining, { if (it) "left" else "lived" }, { vm.saveLifeRemaining(it) })
        } else {
            TextAction("set your birthday", { vm.settingsSection = "Life"; vm.screen = Screen.Settings }, Modifier.offset(x = (-8).dp))
        }
        if (vm.savedMinutes > 0) Text("${TimeSaved.text(vm.savedMinutes)} given back · let go of ${vm.resisted}", Modifier.padding(top = 22.dp), color = mu, fontSize = 12.sp)
        Row(Modifier.padding(top = 20.dp, bottom = 12.dp)) { TextAction("settings", { vm.screen = Screen.Settings }, Modifier.offset(x = (-8).dp)) }
    }
}

// ---- Today ----

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun TodayPage(vm: EbbViewModel, today: LocalDate) {
    val mu = MaterialTheme.colorScheme.onSurfaceVariant
    val ac = MaterialTheme.colorScheme.primary
    var detail by remember { mutableStateOf<Habit?>(null) }
    var editing by remember { mutableStateOf<Habit?>(null) }
    var editTodo by remember { mutableStateOf<TodoItem?>(null) }
    var text by remember { mutableStateOf("") }
    val week = remember(today) { DayKey.days(today, 7) }

    Column(Modifier.fillMaxSize().padding(horizontal = 20.dp)) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            Text("habits", Modifier.padding(top = 18.dp, bottom = 4.dp), color = mu, fontSize = 12.sp)
            val habits = vm.activeHabits()
            if (habits.isEmpty()) Text("none yet. add one in settings.", color = mu, fontSize = 14.sp, modifier = Modifier.padding(vertical = 6.dp))
            habits.forEach { h ->
                val due = h.isExpected(today)
                Row(Modifier.fillMaxWidth().combinedClickable(onClick = { vm.tapHabit(h) }, onLongClick = { detail = h }).padding(vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(if (h.isDone(today)) "[x]" else "[ ]", color = if (h.isDone(today)) ac else mu, fontSize = 15.sp)
                    Text("  " + (if (h.isCounted) "${h.name.lowercase()} ${h.count(today)}/${h.target}" else h.name.lowercase()), Modifier.weight(1f),
                        fontSize = 15.sp, color = if (due) MaterialTheme.colorScheme.onSurface else mu)
                    Text(buildAnnotatedString {
                        week.forEach { d -> withStyle(SpanStyle(color = if (h.isDone(d) || d == today) ac else mu)) { append(if (h.isDone(d)) "■" else "□") } }
                    }, fontSize = 13.sp)
                    Text(" " + h.streak(today) + (if (h.schedule.isWeekly) "w" else "d"), color = mu, fontSize = 12.sp, modifier = Modifier.width(34.dp))
                }
            }
            Text("todo", Modifier.padding(top = 26.dp, bottom = 4.dp), color = mu, fontSize = 12.sp)
            val todos = vm.visibleTodos()
            if (todos.isEmpty()) Text("all clear.", color = mu, fontSize = 14.sp, modifier = Modifier.padding(vertical = 6.dp))
            todos.forEach { t ->
                Row(Modifier.fillMaxWidth().combinedClickable(onClick = { vm.toggleTodo(t) }, onLongClick = { editTodo = t }).padding(vertical = 9.dp)) {
                    Text(if (t.isDone) "[x]" else "[ ]", color = if (t.isDone) ac else mu, fontSize = 15.sp)
                    Text("  " + t.title.lowercase(), fontSize = 15.sp, textDecoration = if (t.isDone) TextDecoration.LineThrough else null,
                        color = if (t.isDone) mu else MaterialTheme.colorScheme.onSurface)
                }
            }
            if (todos.isNotEmpty()) Text("tap to check · hold to edit", Modifier.padding(top = 8.dp), color = mu, fontSize = 12.sp)
        }
        Row(Modifier.fillMaxWidth().padding(top = 8.dp, bottom = 10.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(text, { text = it }, Modifier.weight(1f), singleLine = true, placeholder = { Text("+ add a to-do") },
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Done, capitalization = KeyboardCapitalization.Sentences),
                keyboardActions = KeyboardActions(onDone = { vm.addTodo(text); text = "" }), textStyle = androidx.compose.ui.text.TextStyle(fontSize = 14.sp))
        }
    }
    editing?.let { h -> HabitDialog(h, { editing = null }) { vm.habitsChanged(); editing = null } }
    detail?.let { h -> HabitDetailDialog(vm, h, today, onEdit = { editing = h; detail = null }) { detail = null } }
    editTodo?.let { t ->
        var title by remember(t) { mutableStateOf(t.title) }
        AlertDialog(
            onDismissRequest = { editTodo = null }, title = { Text("edit to-do") },
            text = { OutlinedTextField(title, { title = it }, singleLine = true) },
            confirmButton = { TextButton(onClick = { vm.renameTodo(t, title); editTodo = null }) { Text("save") } },
            dismissButton = { Row { TextButton(onClick = { vm.deleteTodo(t); editTodo = null }) { Text("delete") }; TextButton(onClick = { editTodo = null }) { Text("cancel") } } },
        )
    }
}

// ---- Launcher ----

/** Type to find any app. The top match is highlighted and Enter opens it. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
fun LauncherScreen(vm: EbbViewModel) {
    val rev = vm.rev
    var q by remember { mutableStateOf("") }
    var menu by remember { mutableStateOf<AppInfo?>(null) }
    val results = remember(q, vm.apps) { AppSearch.rank(vm.apps, q) { it.label } }
    val focus = remember { FocusRequester() }
    val mu = MaterialTheme.colorScheme.onSurfaceVariant
    // Pinning is started from Settings, so back goes there; otherwise back goes home.
    BackHandler { if (vm.pickingPin) { vm.pickingPin = false; vm.screen = Screen.Settings } else vm.goHome() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    // In pin mode a tap pins or unpins and the list stays open, so several apps can be added in one go.
    fun open(a: AppInfo) { if (vm.pickingPin) vm.togglePinned(a.pkg) else { vm.screen = Screen.Home; vm.launch(a) } }

    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding().padding(horizontal = 16.dp, vertical = 12.dp)) {
        OutlinedTextField(q, { q = it }, Modifier.fillMaxWidth().focusRequester(focus).onPreviewKeyEvent { e ->
                // A hardware Enter key (external keyboard) opens the top match too.
                val n = e.nativeKeyEvent
                if (n.keyCode == android.view.KeyEvent.KEYCODE_ENTER) {
                    if (n.action == android.view.KeyEvent.ACTION_UP) results.firstOrNull()?.let(::open)
                    true
                } else false
            }, singleLine = true,
            leadingIcon = { Text("›", color = MaterialTheme.colorScheme.primary) }, placeholder = { Text(if (vm.pickingPin) "search apps to pin" else "search apps") },
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Go, capitalization = KeyboardCapitalization.None, autoCorrect = false),
            keyboardActions = KeyboardActions(onGo = { results.firstOrNull()?.let(::open) }))
        LazyColumn(Modifier.weight(1f).padding(top = 8.dp)) {
            itemsIndexed(results, key = { _, a -> a.pkg }) { i, a ->
                val top = i == 0 && q.isNotBlank()
                Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(4.dp)).background(if (top) MaterialTheme.colorScheme.surfaceVariant else androidx.compose.ui.graphics.Color.Transparent)
                    .combinedClickable(onClick = { open(a) }, onLongClick = { menu = a }).padding(horizontal = 10.dp, vertical = 11.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(if (top) "› " else "  ", color = MaterialTheme.colorScheme.primary, fontSize = 16.sp)
                    Text(a.label.lowercase(), Modifier.weight(1f), fontSize = 16.sp)
                    val tags = listOfNotNull(if (a.pkg in vm.pinned) "pinned" else null, if (a.pkg in vm.mindful) "pause" else null).joinToString(" · ")
                    if (tags.isNotEmpty()) Text(tags, color = mu, fontSize = 12.sp)
                }
            }
            if (results.isEmpty()) item { Text("no match.", Modifier.padding(10.dp), color = mu, fontSize = 14.sp) }
        }
        Text(if (vm.pickingPin) "tap to pin or unpin · back when done" else "enter open · hold for options", Modifier.fillMaxWidth().padding(top = 6.dp), color = mu, fontSize = 12.sp, textAlign = androidx.compose.ui.text.style.TextAlign.Center)
    }
    menu?.let { a ->
        androidx.compose.material3.AlertDialog(onDismissRequest = { menu = null }, confirmButton = {}, title = { Text(a.label.lowercase()) }, text = {
            Column {
                TextAction(if (a.pkg in vm.pinned) "unpin from home" else "pin to home", { vm.togglePinned(a.pkg); menu = null })
                TextAction(if (a.pkg in vm.mindful) "remove mindful pause" else "add a mindful pause", { vm.toggleMindful(a.pkg); menu = null })
            }
        })
    }
    if (rev < 0) Text("")
}
