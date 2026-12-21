package com.mpbunce.ebb.core

import org.json.JSONArray
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.ChronoUnit
import java.time.temporal.IsoFields
import java.time.temporal.TemporalAdjusters
import java.util.UUID
import kotlin.math.max

/** A calendar day as "yyyy-MM-dd", so completions don't shift with time zones. */
object DayKey {
    fun key(d: LocalDate): String = d.toString()
    fun date(key: String): LocalDate? = runCatching { LocalDate.parse(key) }.getOrNull()
    fun days(endingOn: LocalDate, count: Int): List<LocalDate> = (count - 1 downTo 0).map { endingOn.minusDays(it.toLong()) }

    /** Calendar weekday numbers as iOS has them: 1 is Sunday ... 7 is Saturday. */
    fun weekday(d: LocalDate): Int = d.dayOfWeek.value % 7 + 1
}

/** Which days a habit is meant for. */
sealed class Schedule {
    object Daily : Schedule()
    data class Days(val days: Set<Int>) : Schedule()
    data class Weekly(val times: Int) : Schedule()

    val isWeekly: Boolean get() = this is Weekly

    fun isScheduled(d: LocalDate): Boolean = when (this) {
        Daily, is Weekly -> true
        is Days -> DayKey.weekday(d) in days
    }

    val label: String
        get() = when (this) {
            Daily -> "Every day"
            is Weekly -> "$times× a week"
            is Days -> when {
                days == setOf(2, 3, 4, 5, 6) -> "Weekdays"
                days == setOf(1, 7) -> "Weekends"
                days.size == 7 -> "Every day"
                else -> listOf(2, 3, 4, 5, 6, 7, 1).filter { it in days }.joinToString(", ") { names[it - 1] }
            }
        }

    fun toJson(): JSONObject = when (this) {
        Daily -> JSONObject().put("t", "daily")
        is Days -> JSONObject().put("t", "days").put("d", JSONArray(days.sorted()))
        is Weekly -> JSONObject().put("t", "weekly").put("n", times)
    }

    companion object {
        val weekdays = Days(setOf(2, 3, 4, 5, 6))
        private val names = listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat")
        fun fromJson(o: JSONObject?): Schedule = when (o?.optString("t")) {
            "days" -> Days((0 until o.getJSONArray("d").length()).map { o.getJSONArray("d").getInt(it) }.toSet())
            "weekly" -> Weekly(o.optInt("n", 1))
            else -> Daily
        }
    }
}

class Habit(
    var id: String = UUID.randomUUID().toString(),
    var name: String,
    var completions: MutableSet<String> = mutableSetOf(),
    var createdAt: LocalDate? = null,
    var schedule: Schedule = Schedule.Daily,
    /** How many a day counts as done: 1 is a plain tick, more counts up (8 glasses). */
    var target: Int = 1,
    var progress: MutableMap<String, Int> = mutableMapOf(),
    /** One missed day a week doesn't break the streak. */
    var allowsSkip: Boolean = false,
    var isArchived: Boolean = false,
    /** Habit stacking: the thing it follows, like "I pour my morning coffee". */
    var cue: String? = null,
    var tinyVersion: String? = null,
    /** Days set aside in advance (sick, travelling). Days off, not misses. */
    var skips: MutableSet<String> = mutableSetOf(),
) {
    val isCounted: Boolean get() = target > 1

    val cueText: String?
        get() {
            val c = cue?.trim().orEmpty()
            if (c.isEmpty()) return null
            val l = c.lowercase()
            return if (l.startsWith("after") || l.startsWith("when") || l.startsWith("before") || l.startsWith("at ")) c else "After $c"
        }

    fun isDone(d: LocalDate) = DayKey.key(d) in completions
    fun isSkipped(d: LocalDate) = DayKey.key(d) in skips

    /** Scheduled and not set aside: a day it's meant to be done. */
    fun isExpected(d: LocalDate) = schedule.isScheduled(d) && !isSkipped(d)

    fun skipsLeft(d: LocalDate): Int {
        val used = skips.mapNotNull { DayKey.date(it) }.count { it.year == d.year && it.month == d.month }
        return max(SKIPS_PER_MONTH - used, 0)
    }

    fun canSkip(d: LocalDate) = !schedule.isWeekly && schedule.isScheduled(d) && !isDone(d) && !isSkipped(d) && skipsLeft(d) > 0

    fun toggleSkip(d: LocalDate) {
        val k = DayKey.key(d)
        if (k in skips) skips.remove(k) else if (canSkip(d)) skips.add(k)
    }

    fun startDay(): LocalDate? {
        val first = completions.mapNotNull { DayKey.date(it) }.minOrNull()
        return listOfNotNull(first, createdAt).minOrNull()
    }

    fun count(d: LocalDate): Int = if (isDone(d)) target else progress[DayKey.key(d)] ?: 0

    /** A tap: ticks a plain habit on or off, or counts one more (back to zero once done). */
    fun toggle(d: LocalDate) {
        val k = DayKey.key(d)
        if (k in completions) { completions.remove(k); progress.remove(k); return }
        val next = (progress[k] ?: 0) + 1
        skips.remove(k)
        if (next >= target) { completions.add(k); progress.remove(k) } else progress[k] = next
    }

    fun decrement(d: LocalDate) {
        val k = DayKey.key(d)
        val cur = count(d)
        if (cur <= 0) return
        completions.remove(k)
        if (cur - 1 == 0) progress.remove(k) else progress[k] = cur - 1
    }

    private fun weekId(d: LocalDate): Int = d.get(IsoFields.WEEK_BASED_YEAR) * 100 + d.get(IsoFields.WEEK_OF_WEEK_BASED_YEAR)

    private fun weekStart(d: LocalDate): LocalDate = d.with(TemporalAdjusters.previousOrSame(DayOfWeek.SUNDAY))

    fun doneInWeek(d: LocalDate): Int {
        val s = weekStart(d)
        val e = s.plusDays(6)
        return completions.mapNotNull { DayKey.date(it) }.count { !it.isBefore(s) && !it.isAfter(e) }
    }

    /**
     * Scheduled days in a row done, ending today, or yesterday if today isn't done yet. Days off don't count
     * against it, and with skips allowed one miss a week is forgiven. Weekly habits count weeks.
     */
    fun streak(asOf: LocalDate): Int {
        (schedule as? Schedule.Weekly)?.let { return weekStreak(it.times, asOf) }
        val start = startDay() ?: return 0
        var day = asOf
        var count = 0
        val skipped = HashSet<Int>()
        var steps = 0
        while (!day.isBefore(start) && steps < 1500) {
            steps++
            val current = day
            day = day.minusDays(1)
            // A day it was done counts even when it wasn't due (a bonus day); a quiet day off doesn't break anything.
            if (!isExpected(current) && !isDone(current)) continue
            if (isDone(current)) count++
            else if (current == asOf) continue
            else if (allowsSkip && weekId(current) !in skipped) skipped.add(weekId(current))
            else break
        }
        return count
    }

    private fun weekStreak(times: Int, asOf: LocalDate): Int {
        val start = startDay() ?: return 0
        var week = asOf
        var count = 0
        var isCurrent = true
        while (!week.isBefore(weekStart(start))) {
            if (doneInWeek(week) >= times) count++ else if (!isCurrent) break
            isCurrent = false
            week = week.minusWeeks(1)
        }
        return count
    }

    /** The longest run it's ever had, by the same rules as [streak]. */
    fun longestStreak(asOf: LocalDate): Int {
        val start = startDay() ?: return 0
        var best = 0
        var run = 0
        val weekly = schedule as? Schedule.Weekly
        if (weekly != null) {
            var week = weekStart(start)
            while (!week.isAfter(asOf)) {
                val isCurrent = weekStart(asOf) == week
                if (doneInWeek(week) >= weekly.times) run++ else if (!isCurrent) run = 0
                best = max(best, run)
                week = week.plusWeeks(1)
            }
            return best
        }
        var day = start
        val skipped = HashSet<Int>()
        while (!day.isAfter(asOf)) {
            if (isDone(day)) { run++; best = max(best, run) }
            else if (isExpected(day) && day != asOf) {
                if (allowsSkip && weekId(day) !in skipped) skipped.add(weekId(day)) else run = 0
            }
            day = day.plusDays(1)
        }
        return best
    }

    fun lastExpectedDay(before: LocalDate): LocalDate? {
        val start = startDay() ?: before
        var day = before
        repeat(14) {
            day = day.minusDays(1)
            if (day.isBefore(start)) return null
            if (isExpected(day)) return day
        }
        return null
    }

    /** Never miss twice: due today, not done yet, and the last time it was due slipped. */
    fun needsComeback(asOf: LocalDate): Boolean {
        if (schedule.isWeekly || !isExpected(asOf) || isDone(asOf)) return false
        val prev = lastExpectedDay(asOf) ?: return false
        return !isDone(prev)
    }

    /** Share of scheduled days done this month so far (today counts once done). */
    fun monthRate(asOf: LocalDate): Double? {
        val from = maxOf(asOf.withDayOfMonth(1), startDay() ?: asOf)
        var scheduled = 0
        var done = 0
        var day = from
        while (!day.isAfter(asOf)) {
            if (isExpected(day)) {
                val d = isDone(day)
                if (day != asOf || d) { scheduled++; if (d) done++ }
            }
            day = day.plusDays(1)
        }
        (schedule as? Schedule.Weekly)?.let {
            val expected = it.times.toDouble() * max(scheduled, 1) / 7
            return if (expected > 0) minOf(done / expected, 1.0) else null
        }
        return if (scheduled > 0) done.toDouble() / scheduled else null
    }

    fun doneCount(lastDays: Int, endingOn: LocalDate): Int = DayKey.days(endingOn, lastDays).count { isDone(it) }

    fun streakText(asOf: LocalDate): String {
        val n = streak(asOf)
        return if (schedule.isWeekly) "$n week${if (n == 1) "" else "s"}" else "$n day${if (n == 1) "" else "s"}"
    }

    fun toJson(): JSONObject = JSONObject().put("id", id).put("name", name)
        .put("completions", JSONArray(completions.sorted())).put("createdAt", createdAt?.toString() ?: JSONObject.NULL)
        .put("schedule", schedule.toJson()).put("target", target)
        .put("progress", JSONObject(progress as Map<*, *>)).put("allowsSkip", allowsSkip).put("isArchived", isArchived)
        .put("cue", cue ?: JSONObject.NULL).put("tiny", tinyVersion ?: JSONObject.NULL).put("skips", JSONArray(skips.sorted()))

    companion object {
        const val SKIPS_PER_MONTH = 2

        /** Habits saved by earlier versions only had a name and completions. */
        fun fromJson(o: JSONObject): Habit {
            fun strings(k: String) = o.optJSONArray(k)?.let { a -> (0 until a.length()).map { a.getString(it) }.toMutableSet() } ?: mutableSetOf()
            val prog = mutableMapOf<String, Int>()
            o.optJSONObject("progress")?.let { p -> p.keys().forEach { k -> prog[k] = p.getInt(k) } }
            return Habit(
                id = o.optString("id", UUID.randomUUID().toString()), name = o.getString("name"), completions = strings("completions"),
                createdAt = o.optString("createdAt").takeIf { it.isNotEmpty() && it != "null" }?.let(DayKey::date),
                schedule = Schedule.fromJson(o.optJSONObject("schedule")), target = max(o.optInt("target", 1), 1), progress = prog,
                allowsSkip = o.optBoolean("allowsSkip"), isArchived = o.optBoolean("isArchived"),
                cue = o.optString("cue").takeIf { it.isNotEmpty() && it != "null" },
                tinyVersion = o.optString("tiny").takeIf { it.isNotEmpty() && it != "null" }, skips = strings("skips"),
            )
        }

        fun listFromJson(text: String): List<Habit> =
            runCatching { JSONArray(text).let { a -> (0 until a.length()).map { fromJson(a.getJSONObject(it)) } } }.getOrDefault(emptyList())

        fun listToJson(list: List<Habit>): String = JSONArray(list.map { it.toJson() }).toString()
    }
}

class TodoItem(
    var id: String = UUID.randomUUID().toString(),
    var title: String,
    /** When it was checked off (epoch ms); null while still to do. */
    var completedAt: Long? = null,
    /** Parked for later. */
    var isSomeday: Boolean = false,
) {
    val isDone: Boolean get() = completedAt != null
}

object Todos {
    /** Drops items checked off on an earlier day, as of [now]. */
    fun clearingFinished(items: List<TodoItem>, now: Long, startOfToday: Long): List<TodoItem> =
        items.filter { it.completedAt?.let { done -> done >= startOfToday } ?: true }

    /** Still to do first (in the order added), then today's finished ones. */
    fun ordered(items: List<TodoItem>): List<TodoItem> = items.filter { !it.isDone } + items.filter { it.isDone }

    fun toJson(list: List<TodoItem>): String = JSONArray(list.map {
        JSONObject().put("id", it.id).put("title", it.title).put("completedAt", it.completedAt ?: JSONObject.NULL).put("someday", it.isSomeday)
    }).toString()

    fun fromJson(text: String): List<TodoItem> = runCatching {
        JSONArray(text).let { a ->
            (0 until a.length()).map {
                val o = a.getJSONObject(it)
                TodoItem(o.optString("id", UUID.randomUUID().toString()), o.getString("title"),
                    if (o.isNull("completedAt") || !o.has("completedAt")) null else o.getLong("completedAt"), o.optBoolean("someday"))
            }
        }
    }.getOrDefault(emptyList())
}

enum class Sex(val label: String, val lifeExpectancy: Double) {
    Female("Female", 81.1), Male("Male", 75.8), Unspecified("Prefer not to say", 78.4)
}

object TimeProgress {
    fun day(now: java.time.LocalDateTime): Double = now.toLocalTime().toSecondOfDay() / 86400.0
    fun week(d: LocalDate): Double = (DayKey.weekday(d) - 1) / 7.0
    fun month(d: LocalDate): Double = (d.dayOfMonth - 1) / d.lengthOfMonth().toDouble()
    fun year(d: LocalDate): Double = (d.dayOfYear - 1) / d.lengthOfYear().toDouble()
}

/** The unit life is counted in on the time page. */
enum class LifeUnit(val label: String) {
    Years("years"), Months("months"), Weeks("weeks"), Days("days"), Hours("hours");

    /** Years show one decimal; everything else is a whole number with separators. */
    fun format(value: Double, locale: java.util.Locale = java.util.Locale.getDefault()): String =
        if (this == Years) String.format(locale, "%,.1f", value) else String.format(locale, "%,d", Math.round(value))

    companion object { fun from(name: String?): LifeUnit = values().firstOrNull { it.name == name } ?: Years }
}

/** Life progress from a birthday and average life expectancy (CDC 2023 US averages). */
class LifeProgress(val birth: LocalDate, val expectancyYears: Double) {
    class Breakdown(val years: Int, val weeks: Int, val days: Int, val isExtraTime: Boolean)

    private val totalDays: Long = (expectancyYears * 365.2425).toLong()
    val end: LocalDate get() = birth.plusDays(totalDays)

    fun fraction(now: LocalDate): Double =
        (ChronoUnit.DAYS.between(birth, now).toDouble() / totalDays).coerceIn(0.0, 1.0)

    fun isInExtraTime(now: LocalDate) = now.isAfter(end)

    fun age(now: LocalDate): Int = ChronoUnit.YEARS.between(birth, now).toInt()

    /** How much time is left (or has been lived) counted in [unit]. Past the average it counts the extra time. */
    fun amount(unit: LifeUnit, remaining: Boolean, now: LocalDate): Double {
        val days = if (remaining) Math.abs(ChronoUnit.DAYS.between(now, end)) else max(ChronoUnit.DAYS.between(birth, now), 0)
        return when (unit) {
            LifeUnit.Years -> days / 365.2425
            LifeUnit.Months -> days / 30.436875
            LifeUnit.Weeks -> days / 7.0
            LifeUnit.Days -> days.toDouble()
            LifeUnit.Hours -> days * 24.0
        }
    }

    /** Time lived so far, or left to go. Once the time left runs out, "remaining" counts the extra time. */
    fun breakdown(remaining: Boolean, now: LocalDate): Breakdown {
        val extra = remaining && isInExtraTime(now)
        val days = if (remaining) Math.abs(ChronoUnit.DAYS.between(now, end)) else max(ChronoUnit.DAYS.between(birth, now), 0)
        val years = days / 365.2425
        return Breakdown(
            if (remaining) Math.round(years).toInt() else years.toInt(),
            Math.round(days / 7.0).toInt(), days.toInt(), extra,
        )
    }
}

/** Time given back: every app you let go at a mindful pause counts a typical visit (an estimate, not real usage). */
object TimeSaved {
    const val DEFAULT_MINUTES = 3
    private val typical = mapOf("youtube" to 7, "tiktok" to 6, "facebook" to 4, "instagram" to 3, "x" to 2, "twitter" to 2, "pinterest" to 2)

    fun minutes(appName: String?, other: Int = DEFAULT_MINUTES): Int = typical[appName?.trim()?.lowercase()] ?: other

    /** "12 min" until there's an hour saved, then "3.2 hours". */
    fun text(totalMinutes: Int): String =
        if (totalMinutes < 60) "$totalMinutes min" else String.format(java.util.Locale.US, "%.1f hours", totalMinutes / 60.0)
}
