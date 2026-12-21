package com.mpbunce.ebb.ui

import android.content.Intent
import android.provider.Settings
import androidx.compose.animation.core.*
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.ebb.AppInfo
import com.mpbunce.ebb.EbbViewModel
import com.mpbunce.ebb.Screen
import com.mpbunce.ebb.core.*
import kotlinx.coroutines.delay
import java.time.LocalDate

@Composable
private fun Page(title: String, vm: EbbViewModel, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding().padding(horizontal = 24.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            TextAction("← Home", { vm.screen = Screen.Home })
            Spacer(Modifier.weight(1f))
            Text(title, style = MaterialTheme.typography.titleMedium)
            Spacer(Modifier.weight(1f)); Spacer(Modifier.width(72.dp))
        }
        content()
    }
}

// ---- All apps ----

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun AppsScreen(vm: EbbViewModel) {
    val rev = vm.rev
    var query by remember { mutableStateOf("") }
    var menu by remember { mutableStateOf<AppInfo?>(null) }
    Page("All apps", vm) {
        OutlinedTextField(query, { query = it }, Modifier.fillMaxWidth(), singleLine = true, placeholder = { Text("Search") })
        val shown = vm.apps.filter { it.label.contains(query, ignoreCase = true) }
        LazyColumn(Modifier.weight(1f)) {
            items(shown, key = { it.pkg }) { a ->
                Row(Modifier.fillMaxWidth().combinedClickable(onClick = { vm.launch(a) }, onLongClick = { menu = a }).padding(vertical = 12.dp)) {
                    Text(a.label, Modifier.weight(1f), fontSize = 20.sp)
                    if (a.pkg in vm.mindful) Caption("mindful")
                    if (a.pkg in vm.pinned) Caption("  pinned")
                }
            }
        }
        Caption("Long-press an app to pin it or add a mindful pause.")
        if (rev < 0) Text("")
    }
    menu?.let { a ->
        AlertDialog(onDismissRequest = { menu = null }, confirmButton = {}, title = { Text(a.label) }, text = {
            Column {
                TextAction(if (a.pkg in vm.pinned) "Unpin from Home" else "Pin to Home", { vm.togglePinned(a.pkg); menu = null })
                TextAction(if (a.pkg in vm.mindful) "Remove mindful pause" else "Add a mindful pause", { vm.toggleMindful(a.pkg); menu = null })
            }
        })
    }
}

/** A breathing countdown before a chosen app: open it, or let it go. */
@Composable
fun MindfulPause(app: AppInfo, onOpen: () -> Unit, onLetGo: () -> Unit) {
    var left by remember(app) { mutableStateOf(5) }
    LaunchedEffect(app) { while (left > 0) { delay(1000); left-- } }
    val t = rememberInfiniteTransition(label = "breathe")
    val s by t.animateFloat(0.6f, 1f, infiniteRepeatable(tween(2500, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "s")
    AlertDialog(
        onDismissRequest = onLetGo,
        title = { Text("Opening ${app.label}") },
        text = {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(120.dp).scale(s).clip(CircleShape).background(MaterialTheme.colorScheme.secondaryContainer))
                Spacer(Modifier.height(16.dp))
                Text(if (left > 0) "Take a breath… $left" else "Still want to?")
            }
        },
        confirmButton = { TextButton(onClick = onOpen, enabled = left == 0) { Text("Open") } },
        dismissButton = { TextButton(onClick = onLetGo) { Text("Let it go") } },
    )
}

// ---- Habits ----

private val scheduleOptions = listOf("Every day" to Schedule.Daily, "Weekdays" to Schedule.weekdays, "Weekends" to Schedule.Days(setOf(1, 7)), "3× a week" to Schedule.Weekly(3))

@Composable
fun HabitsScreen(vm: EbbViewModel) {
    val rev = vm.rev
    var adding by remember { mutableStateOf(false) }
    var detail by remember { mutableStateOf<Habit?>(null) }
    val today = LocalDate.now()
    Page("Habits", vm) {
        LazyColumn(Modifier.weight(1f)) {
            val list = vm.activeHabits()
            if (list.isEmpty()) item { Caption("Nothing yet. Add a habit and tick it off each day.", Modifier.padding(top = 12.dp)) }
            items(list, key = { it.id }) { h ->
                Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(if (h.isDone(today)) "●" else "○", Modifier.clickable { vm.tapHabit(h) }.padding(end = 14.dp, top = 8.dp, bottom = 8.dp),
                        fontSize = 26.sp, color = MaterialTheme.colorScheme.primary)
                    Column(Modifier.weight(1f).clickable { detail = h }.padding(vertical = 6.dp)) {
                        Text(if (h.isCounted) "${h.name}  ${h.count(today)}/${h.target}" else h.name, fontSize = 18.sp)
                        Caption(listOfNotNull(h.schedule.label, h.cueText, if (h.needsComeback(today)) "Never miss twice" else null).joinToString(" · "))
                    }
                    Text(h.streakText(today), color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
        TextAction("+ Add a habit", { adding = true })
        if (rev < 0) Text("")
    }
    if (adding) AddHabitDialog({ adding = false }) { vm.addHabit(it); adding = false }
    detail?.let { h ->
        AlertDialog(onDismissRequest = { detail = null }, confirmButton = { TextButton({ detail = null }) { Text("Done") } }, title = { Text(h.name) },
            text = {
                Column {
                    KeyValue("Streak", h.streakText(today))
                    KeyValue("Best", "${h.longestStreak(today)} ${if (h.schedule.isWeekly) "weeks" else "days"}")
                    KeyValue("Last 30 days", "${h.doneCount(30, today)} done")
                    h.monthRate(today)?.let { KeyValue("This month", "${(it * 100).toInt()}%") }
                    KeyValue("Days off left", "${h.skipsLeft(today)} this month")
                    if (h.isCounted) TextAction("One fewer", { vm.untapHabit(h) })
                    if (h.canSkip(today) || h.isSkipped(today)) TextAction(if (h.isSkipped(today)) "Take today's day off back" else "Take today off", { vm.skipToday(h) })
                    TextAction("Delete habit", { vm.deleteHabit(h); detail = null })
                }
            })
    }
}

@Composable
private fun KeyValue(k: String, v: String) = Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
    Text(k, Modifier.weight(1f), color = MaterialTheme.colorScheme.onSurfaceVariant); Text(v)
}

@Composable
private fun AddHabitDialog(onDismiss: () -> Unit, onAdd: (Habit) -> Unit) {
    var name by remember { mutableStateOf("") }
    var cue by remember { mutableStateOf("") }
    var target by remember { mutableStateOf("1") }
    var schedule by remember { mutableStateOf(scheduleOptions[0]) }
    var forgiving by remember { mutableStateOf(false) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("New habit") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                OutlinedTextField(name, { name = it }, label = { Text("Name") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(cue, { cue = it }, label = { Text("After… (optional)") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(target, { target = it.filter(Char::isDigit).take(3) }, label = { Text("Times a day") }, singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
                Spacer(Modifier.height(8.dp))
                Column {
                    scheduleOptions.chunked(2).forEach { row ->
                        Chips(row, schedule, { it.first }, { schedule = it })
                    }
                }
                Row(Modifier.fillMaxWidth().clickable { forgiving = !forgiving }.padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(forgiving, { forgiving = it }); Text("Forgive one miss a week")
                }
            }
        },
        confirmButton = {
            TextButton(enabled = name.isNotBlank(), onClick = {
                onAdd(Habit(name = name.trim(), schedule = schedule.second, target = target.toIntOrNull()?.coerceAtLeast(1) ?: 1,
                    allowsSkip = forgiving, cue = cue.trim().ifEmpty { null }))
            }) { Text("Add") }
        },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

// ---- To-do ----

@Composable
fun TodoScreen(vm: EbbViewModel) {
    val rev = vm.rev
    var text by remember { mutableStateOf("") }
    Page("To-do", vm) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(text, { text = it }, Modifier.weight(1f), singleLine = true, placeholder = { Text("Add something") })
            TextAction("Add", { vm.addTodo(text); text = "" })
        }
        LazyColumn(Modifier.weight(1f).padding(top = 8.dp)) {
            val list = vm.visibleTodos()
            if (list.isEmpty()) item { Caption("All clear.", Modifier.padding(top = 12.dp)) }
            items(list, key = { it.id }) { t ->
                Row(Modifier.fillMaxWidth().padding(vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(if (t.isDone) "●" else "○", Modifier.clickable { vm.toggleTodo(t) }.padding(end = 14.dp, top = 8.dp, bottom = 8.dp),
                        fontSize = 26.sp, color = MaterialTheme.colorScheme.primary)
                    Text(t.title, Modifier.weight(1f), fontSize = 18.sp, textDecoration = if (t.isDone) TextDecoration.LineThrough else null,
                        color = if (t.isDone) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface)
                    TextAction("Delete", { vm.deleteTodo(t) })
                }
            }
        }
        Caption("Finished items clear at midnight.", Modifier.padding(bottom = 8.dp))
        if (rev < 0) Text("")
    }
}

// ---- Settings ----

@Composable
fun SettingsScreen(vm: EbbViewModel) {
    val rev = vm.rev
    val ctx = LocalContext.current
    var y by remember { mutableStateOf(vm.birth?.year?.toString() ?: "") }
    var m by remember { mutableStateOf(vm.birth?.monthValue?.toString() ?: "") }
    var d by remember { mutableStateOf(vm.birth?.dayOfMonth?.toString() ?: "") }
    fun save() {
        val date = runCatching { LocalDate.of(y.toInt(), m.toInt(), d.toInt()) }.getOrNull()
        if (date != null && date.isBefore(LocalDate.now()) && date.year > 1900) vm.saveBirth(date)
    }
    Page("Settings", vm) {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            Label("Home screen")
            Text("Make Ebb your home screen so it opens whenever you press Home.", style = MaterialTheme.typography.bodyMedium)
            TextAction("Choose default home app", { ctx.startActivity(Intent(Settings.ACTION_HOME_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) })

            Label("Life progress")
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val kb = KeyboardOptions(keyboardType = KeyboardType.Number)
                OutlinedTextField(y, { y = it.filter(Char::isDigit).take(4); save() }, Modifier.weight(1.4f), label = { Text("Year") }, singleLine = true, keyboardOptions = kb)
                OutlinedTextField(m, { m = it.filter(Char::isDigit).take(2); save() }, Modifier.weight(1f), label = { Text("Month") }, singleLine = true, keyboardOptions = kb)
                OutlinedTextField(d, { d = it.filter(Char::isDigit).take(2); save() }, Modifier.weight(1f), label = { Text("Day") }, singleLine = true, keyboardOptions = kb)
            }
            Spacer(Modifier.height(8.dp))
            Chips(Sex.values().toList(), vm.sex, { it.label }, { vm.saveSex(it) })
            Caption("Uses US averages (CDC 2023). Stays on this phone.", Modifier.padding(top = 6.dp))

            Label("Mindful pause")
            Text("Other apps count as ${vm.otherMinutes} minutes a visit when you let them go.", style = MaterialTheme.typography.bodyMedium)
            Row { TextAction("−", { vm.saveOtherMinutes(vm.otherMinutes - 1) }); TextAction("+", { vm.saveOtherMinutes(vm.otherMinutes + 1) }) }
            Caption("Android doesn't share real usage with apps, so time given back is an estimate. ${vm.mindful.size} app(s) have a pause.")
            if (rev < 0) Text("")
        }
    }
}
