package com.mpbunce.ebb

import android.app.Application
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import com.mpbunce.ebb.core.*
import java.time.LocalDate

data class AppInfo(val label: String, val pkg: String)

enum class Screen { Home, Launcher, Settings }

class EbbViewModel(app: Application) : AndroidViewModel(app) {
    private val prefs = app.getSharedPreferences("ebb", Context.MODE_PRIVATE)
    private val pm: PackageManager = app.packageManager

    /** Bumped on every change so screens reading it redraw (habits are mutable objects). */
    var rev by mutableStateOf(0); private set
    var screen by mutableStateOf(Screen.Home)
    /** Bumped when Home is pressed so the pager returns to the apps page. */
    var homeTick by mutableStateOf(0); private set
    var theme by mutableStateOf(ThemeId.from(prefs.getString("theme", null)))
    /** 24-hour clock; starts as the phone's own setting. */
    var clock24 by mutableStateOf(prefs.getBoolean("clock24", android.text.format.DateFormat.is24HourFormat(app)))
    fun saveClock24(on: Boolean) { clock24 = on; prefs.edit().putBoolean("clock24", on).apply() }

    /** How the life bar is counted: the unit, and time left versus time lived. */
    var lifeUnit by mutableStateOf(LifeUnit.from(prefs.getString("lifeUnit", null)))
    var lifeRemaining by mutableStateOf(prefs.getBoolean("lifeRemaining", true))
    fun saveLifeUnit(u: LifeUnit) { lifeUnit = u; prefs.edit().putString("lifeUnit", u.name).apply() }
    fun saveLifeRemaining(on: Boolean) { lifeRemaining = on; prefs.edit().putBoolean("lifeRemaining", on).apply() }

    fun goHome() { screen = Screen.Home; pickingPin = false; settingsSection = null; homeTick++ }
    fun saveTheme(t: ThemeId) { theme = t; prefs.edit().putString("theme", t.name).apply() }

    var habits: List<Habit> = Habit.listFromJson(prefs.getString("habits", "") ?: "")
    var todos: List<TodoItem> = Todos.fromJson(prefs.getString("todos", "") ?: "")
    var apps: List<AppInfo> = emptyList(); private set
    var pinned: List<String> = (prefs.getString("pinned", "") ?: "").split("\n").filter { it.isNotBlank() }
    var mindful: Set<String> = (prefs.getString("mindful", "") ?: "").split("\n").filter { it.isNotBlank() }.toSet()
    var birth: LocalDate? = prefs.getString("birth", null)?.let(DayKey::date)
    var sex: Sex = runCatching { Sex.valueOf(prefs.getString("sex", "Unspecified")!!) }.getOrDefault(Sex.Unspecified)
    var otherMinutes: Int = prefs.getInt("otherMinutes", TimeSaved.DEFAULT_MINUTES)
    var resisted: Int = prefs.getInt("resisted", 0)
    var savedMinutes: Int = prefs.getInt("savedMinutes", 0)

    /** The app waiting at a mindful pause, if any. */
    var pausing by mutableStateOf<AppInfo?>(null)
    /** The launcher is open to pin apps rather than to open them. */
    var pickingPin by mutableStateOf(false)
    /** Which settings page is open (a section name), or null for the index. */
    var settingsSection by mutableStateOf<String?>(null)

    init { loadApps() }

    val life: LifeProgress? get() = birth?.let { LifeProgress(it, sex.lifeExpectancy) }

    /** Checked-off to-dos from earlier days are gone. */
    private fun startOfToday(): Long = LocalDate.now().atStartOfDay(java.time.ZoneId.systemDefault()).toInstant().toEpochMilli()

    fun visibleTodos(): List<TodoItem> = Todos.ordered(Todos.clearingFinished(todos, System.currentTimeMillis(), startOfToday()))

    fun loadApps() {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        apps = pm.queryIntentActivities(intent, 0)
            .map { AppInfo(it.loadLabel(pm).toString(), it.activityInfo.packageName) }
            .filter { it.pkg != getApplication<Application>().packageName }
            .distinctBy { it.pkg }.sortedBy { it.label.lowercase() }
        bump()
    }

    fun app(pkg: String) = apps.firstOrNull { it.pkg == pkg }

    private fun bump() { rev++ }

    fun launch(info: AppInfo) {
        if (info.pkg in mindful) { pausing = info; return }
        open(info)
    }

    private fun open(info: AppInfo) {
        val i = pm.getLaunchIntentForPackage(info.pkg) ?: return
        i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        getApplication<Application>().startActivity(i)
    }

    /** Opened after the pause. */
    fun continueAfterPause() { pausing?.let(::open); pausing = null }

    /** Backed out at the pause: counts the time a typical visit would have taken. */
    fun letGo() {
        val a = pausing ?: return
        resisted++
        savedMinutes += TimeSaved.minutes(a.label, otherMinutes)
        prefs.edit().putInt("resisted", resisted).putInt("savedMinutes", savedMinutes).apply()
        pausing = null
        bump()
    }

    fun movePinned(pkg: String, delta: Int) {
        pinned = com.mpbunce.ebb.core.movePinned(pinned, pkg, delta)
        prefs.edit().putString("pinned", pinned.joinToString("\n")).apply(); bump()
    }

    fun togglePinned(pkg: String) {
        pinned = if (pkg in pinned) pinned - pkg else pinned + pkg
        prefs.edit().putString("pinned", pinned.joinToString("\n")).apply(); bump()
    }

    fun toggleMindful(pkg: String) {
        mindful = if (pkg in mindful) mindful - pkg else mindful + pkg
        prefs.edit().putString("mindful", mindful.joinToString("\n")).apply(); bump()
    }

    // Habits
    private fun saveHabits() { prefs.edit().putString("habits", Habit.listToJson(habits)).apply(); bump() }
    /** Call after editing a habit in place. */
    fun habitsChanged() = saveHabits()
    fun activeHabits() = habits.filter { !it.isArchived }
    fun addHabit(h: Habit) { h.createdAt = LocalDate.now(); habits = habits + h; saveHabits() }
    fun tapHabit(h: Habit) { h.toggle(LocalDate.now()); saveHabits() }
    fun untapHabit(h: Habit) { h.decrement(LocalDate.now()); saveHabits() }
    fun skipToday(h: Habit) { h.toggleSkip(LocalDate.now()); saveHabits() }
    fun deleteHabit(h: Habit) { habits = habits - h; saveHabits() }

    // To-dos
    private fun saveTodos() { prefs.edit().putString("todos", Todos.toJson(todos)).apply(); bump() }
    fun addTodo(title: String) { if (title.isNotBlank()) { todos = todos + TodoItem(title = title.trim()); saveTodos() } }
    fun toggleTodo(t: TodoItem) { t.completedAt = if (t.isDone) null else System.currentTimeMillis(); saveTodos() }
    fun renameTodo(t: TodoItem, title: String) { if (title.isNotBlank()) { t.title = title.trim(); saveTodos() } }
    fun deleteTodo(t: TodoItem) { todos = todos - t; saveTodos() }

    // Settings
    fun saveBirth(d: LocalDate?) { birth = d; prefs.edit().putString("birth", d?.toString()).apply(); bump() }
    fun saveSex(s: Sex) { sex = s; prefs.edit().putString("sex", s.name).apply(); bump() }
    fun saveOtherMinutes(m: Int) { otherMinutes = m.coerceIn(1, 60); prefs.edit().putInt("otherMinutes", otherMinutes).apply(); bump() }
}
