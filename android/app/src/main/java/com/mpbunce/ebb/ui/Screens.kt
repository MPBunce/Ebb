package com.mpbunce.ebb.ui

import android.content.Intent
import android.provider.Settings
import androidx.activity.compose.BackHandler
import androidx.compose.animation.core.*
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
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
import androidx.compose.ui.unit.dp
import com.mpbunce.ebb.AppInfo
import com.mpbunce.ebb.EbbViewModel
import com.mpbunce.ebb.Screen
import com.mpbunce.ebb.core.*
import kotlinx.coroutines.delay
import java.time.LocalDate

@Composable
private fun Page(title: String, vm: EbbViewModel, back: String = "← home", onBack: () -> Unit = { vm.goHome() }, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding().padding(horizontal = 20.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            TextAction(back, onBack, Modifier.offset(x = (-8).dp))
            Spacer(Modifier.weight(1f))
            Text(title, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        content()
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
        title = { Text("opening ${app.label.lowercase()}") },
        text = {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.size(120.dp).scale(s).clip(CircleShape).background(MaterialTheme.colorScheme.primary.copy(alpha = 0.35f)))
                Spacer(Modifier.height(16.dp))
                Text(if (left > 0) "take a breath… $left" else "still want to?")
            }
        },
        confirmButton = { TextButton(onClick = onOpen, enabled = left == 0) { Text("open") } },
        dismissButton = { TextButton(onClick = onLetGo) { Text("let it go") } },
    )
}

private enum class Repeat(val label: String) { Every("every day"), Days("some days"), Weekly("n× a week") }
private val dayChips = listOf(2 to "m", 3 to "t", 4 to "w", 5 to "t", 6 to "f", 7 to "s", 1 to "s")

/** Adds a habit, or edits [initial] in place: name, cue, times a day, which days, and forgiveness. */
@Composable
fun HabitDialog(initial: Habit?, onDismiss: () -> Unit, onSave: (Habit) -> Unit) {
    var name by remember { mutableStateOf(initial?.name ?: "") }
    var cue by remember { mutableStateOf(initial?.cue ?: "") }
    var target by remember { mutableStateOf((initial?.target ?: 1).toString()) }
    val sch = initial?.schedule
    var repeat by remember { mutableStateOf(when (sch) { is Schedule.Days -> Repeat.Days; is Schedule.Weekly -> Repeat.Weekly; else -> Repeat.Every }) }
    var days by remember { mutableStateOf((sch as? Schedule.Days)?.days ?: setOf(2, 3, 4, 5, 6)) }
    var times by remember { mutableStateOf((sch as? Schedule.Weekly)?.times ?: 3) }
    var forgiving by remember { mutableStateOf(initial?.allowsSkip ?: false) }
    val ac = MaterialTheme.colorScheme.primary
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (initial == null) "new habit" else "edit habit") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                OutlinedTextField(name, { name = it }, label = { Text("name") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(cue, { cue = it }, label = { Text("after… (optional)") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(target, { target = it.filter(Char::isDigit).take(3) }, label = { Text("times a day") }, singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
                Spacer(Modifier.height(10.dp))
                Repeat.values().toList().chunked(2).forEach { row -> Chips(row, repeat, { it.label }, { repeat = it }) }
                if (repeat == Repeat.Days) {
                    Row(Modifier.padding(top = 10.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        dayChips.forEach { (n, l) ->
                            val on = n in days
                            Box(Modifier.size(34.dp).clip(CircleShape).background(if (on) ac else androidx.compose.ui.graphics.Color.Transparent)
                                .border(1.dp, if (on) ac else MaterialTheme.colorScheme.onSurfaceVariant, CircleShape)
                                .clickable { days = if (on) days - n else days + n }, contentAlignment = Alignment.Center) {
                                Text(l, color = if (on) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant)
                            }
                        }
                    }
                }
                if (repeat == Repeat.Weekly) {
                    Row(Modifier.padding(top = 6.dp), verticalAlignment = Alignment.CenterVertically) {
                        TextAction("−", { times = (times - 1).coerceAtLeast(1) })
                        Text("$times× a week")
                        TextAction("+", { times = (times + 1).coerceAtMost(7) })
                    }
                }
                Row(Modifier.fillMaxWidth().clickable { forgiving = !forgiving }.padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(forgiving, { forgiving = it }); Text("forgive one miss a week")
                }
            }
        },
        confirmButton = {
            TextButton(enabled = name.isNotBlank(), onClick = {
                val schedule = when (repeat) {
                    Repeat.Every -> Schedule.Daily
                    Repeat.Days -> if (days.isEmpty()) Schedule.Daily else Schedule.Days(days)
                    Repeat.Weekly -> Schedule.Weekly(times)
                }
                val goal = target.toIntOrNull()?.coerceAtLeast(1) ?: 1
                if (initial == null) {
                    onSave(Habit(name = name.trim(), schedule = schedule, target = goal, allowsSkip = forgiving, cue = cue.trim().ifEmpty { null }))
                } else {
                    initial.name = name.trim(); initial.cue = cue.trim().ifEmpty { null }; initial.target = goal
                    initial.schedule = schedule; initial.allowsSkip = forgiving
                    onSave(initial)
                }
            }) { Text("save") }
        },
        dismissButton = { TextButton(onDismiss) { Text("cancel") } },
    )
}

@Composable
fun HabitDetailDialog(vm: EbbViewModel, h: Habit, today: LocalDate, onEdit: () -> Unit, onClose: () -> Unit) {
    AlertDialog(onDismissRequest = onClose, confirmButton = { TextButton(onClose) { Text("done") } }, title = { Text(h.name.lowercase()) },
        text = {
            Column {
                h.cueText?.let { Caption(it.lowercase(), Modifier.padding(bottom = 6.dp)) }
                KeyValue("streak", h.streakText(today))
                KeyValue("best", h.longestStreak(today).let { n -> "$n " + (if (h.schedule.isWeekly) "week" else "day") + (if (n == 1) "" else "s") })
                KeyValue("last 30 days", "${h.doneCount(30, today)} done")
                h.monthRate(today)?.let { KeyValue("this month", "${(it * 100).toInt()}%") }
                KeyValue("days off left", "${h.skipsLeft(today)} this month")
                if (h.isCounted) TextAction("one fewer", { vm.untapHabit(h) })
                if (h.canSkip(today) || h.isSkipped(today)) TextAction(if (h.isSkipped(today)) "take today's day off back" else "take today off", { vm.skipToday(h) })
                TextAction("edit habit", onEdit)
                TextAction("delete habit", { vm.deleteHabit(h); onClose() })
            }
        })
}

@Composable
private fun KeyValue(k: String, v: String) = Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
    Text(k, Modifier.weight(1f), color = MaterialTheme.colorScheme.onSurfaceVariant); Text(v)
}

// ---- Settings ----

private enum class Section(val label: String) {
    Appearance("appearance"), Home("home screen"), Habits("habits"), Life("life"), Pause("mindful pause")
}

/** An index of groups; each opens its own small page. */
@Composable
fun SettingsScreen(vm: EbbViewModel) {
    val rev = vm.rev
    val ctx = LocalContext.current
    val section = vm.settingsSection?.let { n -> Section.values().firstOrNull { it.name == n } }
    var addingHabit by remember { mutableStateOf(false) }
    BackHandler(enabled = section != null) { vm.settingsSection = null }
    fun pickBirthday() {
        val start = vm.birth ?: LocalDate.of(1990, 1, 1)
        android.app.DatePickerDialog(ctx, { _, y, m, d ->
            val date = LocalDate.of(y, m + 1, d)
            if (date.isBefore(LocalDate.now())) vm.saveBirth(date)
        }, start.year, start.monthValue - 1, start.dayOfMonth).apply { datePicker.maxDate = System.currentTimeMillis() }.show()
    }
    if (addingHabit) HabitDialog(null, { addingHabit = false }) { vm.addHabit(it); addingHabit = false }

    val current = section
    if (current == null) {
        Page("settings", vm) {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                Spacer(Modifier.height(12.dp))
                Section.values().forEach { sec ->
                    val summary = when (sec) {
                        Section.Appearance -> "${vm.theme.label.lowercase()} · ${if (vm.clock24) "24-hour" else "12-hour"}"
                        Section.Home -> "${vm.pinned.size} pinned"
                        Section.Habits -> if (vm.habits.isEmpty()) "none yet" else "${vm.habits.size}"
                        Section.Life -> if (vm.birth == null) "birthday not set" else "birthday set"
                        Section.Pause -> "${vm.mindful.size} app(s) · ${vm.otherMinutes} min"
                    }
                    Row(Modifier.fillMaxWidth().clip(RoundedCornerShape(6.dp)).clickable { vm.settingsSection = sec.name }.padding(vertical = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(sec.label, Modifier.weight(1f), style = MaterialTheme.typography.titleMedium)
                        Text(summary, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
                        Text("  ›", color = MaterialTheme.colorScheme.primary)
                    }
                }
                if (rev < 0) Text("")
            }
        }
    } else {
        Page(current.label, vm, back = "← settings", onBack = { vm.settingsSection = null }) {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                when (current) {
                    Section.Appearance -> {
                        Label("theme")
                        ThemeId.values().toList().chunked(2).forEach { row -> Chips(row, vm.theme, { it.label.lowercase() }, { vm.saveTheme(it) }) }
                        Label("clock")
                        Chips(listOf(true, false), vm.clock24, { if (it) "24-hour" else "12-hour" }, { vm.saveClock24(it) })
                    }
                    Section.Home -> {
                        Label("home screen")
                        Text("make ebb your home screen so it opens whenever you press home.", style = MaterialTheme.typography.bodyMedium)
                        TextAction("choose default home app", { ctx.startActivity(Intent(Settings.ACTION_HOME_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }, Modifier.offset(x = (-8).dp))
                        Label("pinned apps")
                        Text("${vm.pinned.size} pinned. hold one on the apps page to move or unpin it.", style = MaterialTheme.typography.bodyMedium)
                        TextAction("+ pin an app", { vm.pickingPin = true; vm.screen = Screen.Launcher }, Modifier.offset(x = (-8).dp))
                        Caption("page order: apps, today, time. swipe up for all apps, hold the apps page to come back here.", Modifier.padding(top = 8.dp))
                    }
                    Section.Habits -> {
                        Label("habits")
                        Text(if (vm.habits.isEmpty()) "none yet." else "${vm.habits.size} habit(s). hold one on the today page to edit or remove it.", style = MaterialTheme.typography.bodyMedium)
                        TextAction("+ add a habit", { addingHabit = true }, Modifier.offset(x = (-8).dp))
                    }
                    Section.Life -> {
                        Label("birthday")
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(vm.birth?.toString() ?: "not set", Modifier.weight(1f), color = if (vm.birth == null) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface)
                            TextAction(if (vm.birth == null) "set birthday" else "change", { pickBirthday() })
                            if (vm.birth != null) TextAction("clear", { vm.saveBirth(null) })
                        }
                        Label("life expectancy")
                        Sex.values().toList().chunked(2).forEach { row -> Chips(row, vm.sex, { it.label.lowercase() }, { vm.saveSex(it) }) }
                        Caption("uses us averages (cdc 2023). stays on this phone.", Modifier.padding(top = 6.dp))
                        Label("count it in")
                        LifeUnit.values().toList().chunked(3).forEach { row -> Chips(row, vm.lifeUnit, { it.label }, { vm.saveLifeUnit(it) }) }
                        Spacer(Modifier.height(4.dp))
                        Chips(listOf(true, false), vm.lifeRemaining, { if (it) "time left" else "time lived" }, { vm.saveLifeRemaining(it) })
                        Caption("also changeable right on the time page.", Modifier.padding(top = 6.dp))
                    }
                    Section.Pause -> {
                        Label("mindful pause")
                        Text("other apps count as ${vm.otherMinutes} minutes a visit when you let them go.", style = MaterialTheme.typography.bodyMedium)
                        Row { TextAction("−", { vm.saveOtherMinutes(vm.otherMinutes - 1) }); TextAction("+", { vm.saveOtherMinutes(vm.otherMinutes + 1) }) }
                        Caption("android doesn't share real usage with apps, so time given back is an estimate. ${vm.mindful.size} app(s) have a pause.")
                    }
                }
                if (rev < 0) Text("")
            }
        }
    }
}
