package com.mpbunce.ebb.ui

import android.content.Intent
import android.provider.Settings
import androidx.compose.animation.core.*
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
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
import androidx.compose.ui.unit.dp
import com.mpbunce.ebb.AppInfo
import com.mpbunce.ebb.EbbViewModel
import com.mpbunce.ebb.core.*
import kotlinx.coroutines.delay
import java.time.LocalDate

@Composable
private fun Page(title: String, vm: EbbViewModel, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().imePadding().padding(horizontal = 20.dp)) {
        Row(Modifier.fillMaxWidth().padding(top = 12.dp, bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            TextAction("← home", { vm.goHome() }, Modifier.offset(x = (-8).dp))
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

private val scheduleOptions = listOf("every day" to Schedule.Daily, "weekdays" to Schedule.weekdays, "weekends" to Schedule.Days(setOf(1, 7)), "3× a week" to Schedule.Weekly(3))

@Composable
fun AddHabitDialog(onDismiss: () -> Unit, onAdd: (Habit) -> Unit) {
    var name by remember { mutableStateOf("") }
    var cue by remember { mutableStateOf("") }
    var target by remember { mutableStateOf("1") }
    var schedule by remember { mutableStateOf(scheduleOptions[0]) }
    var forgiving by remember { mutableStateOf(false) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("new habit") },
        text = {
            Column(Modifier.verticalScroll(rememberScrollState())) {
                OutlinedTextField(name, { name = it }, label = { Text("name") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(cue, { cue = it }, label = { Text("after… (optional)") }, singleLine = true)
                Spacer(Modifier.height(8.dp))
                OutlinedTextField(target, { target = it.filter(Char::isDigit).take(3) }, label = { Text("times a day") }, singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number))
                Spacer(Modifier.height(8.dp))
                scheduleOptions.chunked(2).forEach { row -> Chips(row, schedule, { it.first }, { schedule = it }) }
                Row(Modifier.fillMaxWidth().clickable { forgiving = !forgiving }.padding(top = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Checkbox(forgiving, { forgiving = it }); Text("forgive one miss a week")
                }
            }
        },
        confirmButton = {
            TextButton(enabled = name.isNotBlank(), onClick = {
                onAdd(Habit(name = name.trim(), schedule = schedule.second, target = target.toIntOrNull()?.coerceAtLeast(1) ?: 1,
                    allowsSkip = forgiving, cue = cue.trim().ifEmpty { null }))
            }) { Text("add") }
        },
        dismissButton = { TextButton(onDismiss) { Text("cancel") } },
    )
}

@Composable
fun HabitDetailDialog(vm: EbbViewModel, h: Habit, today: LocalDate, onClose: () -> Unit) {
    AlertDialog(onDismissRequest = onClose, confirmButton = { TextButton(onClose) { Text("done") } }, title = { Text(h.name.lowercase()) },
        text = {
            Column {
                h.cueText?.let { Caption(it.lowercase(), Modifier.padding(bottom = 6.dp)) }
                KeyValue("streak", h.streakText(today))
                KeyValue("best", "${h.longestStreak(today)} ${if (h.schedule.isWeekly) "weeks" else "days"}")
                KeyValue("last 30 days", "${h.doneCount(30, today)} done")
                h.monthRate(today)?.let { KeyValue("this month", "${(it * 100).toInt()}%") }
                KeyValue("days off left", "${h.skipsLeft(today)} this month")
                if (h.isCounted) TextAction("one fewer", { vm.untapHabit(h) })
                if (h.canSkip(today) || h.isSkipped(today)) TextAction(if (h.isSkipped(today)) "take today's day off back" else "take today off", { vm.skipToday(h) })
                TextAction("delete habit", { vm.deleteHabit(h); onClose() })
            }
        })
}

@Composable
private fun KeyValue(k: String, v: String) = Row(Modifier.fillMaxWidth().padding(vertical = 3.dp)) {
    Text(k, Modifier.weight(1f), color = MaterialTheme.colorScheme.onSurfaceVariant); Text(v)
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
    Page("settings", vm) {
        Column(Modifier.verticalScroll(rememberScrollState())) {
            Label("theme")
            ThemeId.values().toList().chunked(2).forEach { row -> Chips(row, vm.theme, { it.label.lowercase() }, { vm.saveTheme(it) }) }

            Label("home screen")
            Text("make ebb your home screen so it opens whenever you press home.", style = MaterialTheme.typography.bodyMedium)
            TextAction("choose default home app", { ctx.startActivity(Intent(Settings.ACTION_HOME_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }, Modifier.offset(x = (-8).dp))

            Label("life progress")
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                val kb = KeyboardOptions(keyboardType = KeyboardType.Number)
                OutlinedTextField(y, { y = it.filter(Char::isDigit).take(4); save() }, Modifier.weight(1.4f), label = { Text("year") }, singleLine = true, keyboardOptions = kb)
                OutlinedTextField(m, { m = it.filter(Char::isDigit).take(2); save() }, Modifier.weight(1f), label = { Text("month") }, singleLine = true, keyboardOptions = kb)
                OutlinedTextField(d, { d = it.filter(Char::isDigit).take(2); save() }, Modifier.weight(1f), label = { Text("day") }, singleLine = true, keyboardOptions = kb)
            }
            Spacer(Modifier.height(8.dp))
            Sex.values().toList().chunked(2).forEach { row -> Chips(row, vm.sex, { it.label.lowercase() }, { vm.saveSex(it) }) }
            Caption("uses us averages (cdc 2023). stays on this phone.", Modifier.padding(top = 6.dp))

            Label("mindful pause")
            Text("other apps count as ${vm.otherMinutes} minutes a visit when you let them go.", style = MaterialTheme.typography.bodyMedium)
            Row { TextAction("−", { vm.saveOtherMinutes(vm.otherMinutes - 1) }); TextAction("+", { vm.saveOtherMinutes(vm.otherMinutes + 1) }) }
            Caption("android doesn't share real usage with apps, so time given back is an estimate. ${vm.mindful.size} app(s) have a pause.")
            if (rev < 0) Text("")
        }
    }
}
