package com.mpbunce.ebb.ui

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.mpbunce.ebb.EbbViewModel
import com.mpbunce.ebb.Screen
import com.mpbunce.ebb.core.*
import kotlinx.coroutines.delay
import java.time.LocalDate
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import java.util.Locale

@Composable
fun HomeScreen(vm: EbbViewModel) {
    val rev = vm.rev
    var now by remember { mutableStateOf(LocalDateTime.now()) }
    LaunchedEffect(Unit) { while (true) { now = LocalDateTime.now(); delay(15_000) } }
    val today = now.toLocalDate()

    Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding().padding(horizontal = 28.dp)) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState())) {
            Spacer(Modifier.height(36.dp))
            Text(now.format(DateTimeFormatter.ofPattern("H:mm")), fontSize = 64.sp, fontWeight = FontWeight.Light)
            Text(now.format(DateTimeFormatter.ofPattern("EEEE, MMMM d", Locale.getDefault())), color = MaterialTheme.colorScheme.onSurfaceVariant)

            Spacer(Modifier.height(24.dp))
            val pinned = vm.pinned.mapNotNull { vm.app(it) }
            if (pinned.isEmpty()) Caption("Long-press an app in All apps to pin it here.")
            pinned.forEach { a ->
                Text(a.label, Modifier.fillMaxWidth().clickable { vm.launch(a) }.padding(vertical = 9.dp), fontSize = 24.sp)
            }

            Label("Time")
            Progress("Today", TimeProgress.day(now))
            Progress("This week", TimeProgress.week(today))
            Progress("This month", TimeProgress.month(today))
            Progress("This year", TimeProgress.year(today))
            vm.life?.let { l ->
                val left = l.breakdown(true, today)
                Spacer(Modifier.height(6.dp))
                Text(
                    if (left.isExtraTime) "Life: extra time, ${left.years} years past the average"
                    else "Life: ${(l.fraction(today) * 100).toInt()}% · ${left.years} years, ${left.weeks} weeks left",
                    style = MaterialTheme.typography.bodyMedium,
                )
            }

            val habits = vm.activeHabits().filter { it.isExpected(today) }
            if (habits.isNotEmpty()) {
                Label("Habits")
                habits.take(5).forEach { h ->
                    Row(Modifier.fillMaxWidth().clickable { vm.tapHabit(h) }.padding(vertical = 7.dp), verticalAlignment = androidx.compose.ui.Alignment.CenterVertically) {
                        val c = h.count(today)
                        Text(if (h.isDone(today)) "●" else "○", Modifier.width(28.dp), color = MaterialTheme.colorScheme.primary)
                        Text(if (h.isCounted) "${h.name}  $c/${h.target}" else h.name, Modifier.weight(1f))
                        Caption(h.streakText(today))
                    }
                }
            }

            val open = vm.visibleTodos().take(4)
            if (open.isNotEmpty()) {
                Label("To-do")
                open.forEach { t ->
                    Row(Modifier.fillMaxWidth().clickable { vm.toggleTodo(t) }.padding(vertical = 7.dp)) {
                        Text(if (t.isDone) "●" else "○", Modifier.width(28.dp), color = MaterialTheme.colorScheme.primary)
                        Text(t.title, color = if (t.isDone) MaterialTheme.colorScheme.onSurfaceVariant else MaterialTheme.colorScheme.onSurface,
                            textDecoration = if (t.isDone) androidx.compose.ui.text.style.TextDecoration.LineThrough else null)
                    }
                }
            }
            if (vm.savedMinutes > 0) {
                Label("Given back")
                Text("${TimeSaved.text(vm.savedMinutes)} · let go of ${vm.resisted} app${if (vm.resisted == 1) "" else "s"}")
            }
            Spacer(Modifier.height(24.dp))
        }
        Row(Modifier.fillMaxWidth().padding(bottom = 8.dp), horizontalArrangement = Arrangement.SpaceBetween) {
            TextAction("All apps", { vm.screen = Screen.Apps })
            TextAction("Habits", { vm.screen = Screen.Habits })
            TextAction("To-do", { vm.screen = Screen.Todo })
            TextAction("Settings", { vm.screen = Screen.Settings })
        }
    }
    if (rev < 0) Text("") // keeps the change counter read, so edits redraw
}

@Composable
private fun Progress(label: String, fraction: Double) {
    Column(Modifier.padding(vertical = 5.dp)) {
        Row {
            Text(label, Modifier.weight(1f), style = MaterialTheme.typography.bodyMedium)
            Caption("${(fraction * 100).toInt()}%")
        }
        Spacer(Modifier.height(5.dp))
        Bar(fraction)
    }
}
