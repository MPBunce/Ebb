package com.mpbunce.ebb

import com.mpbunce.ebb.core.*
import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate

private fun d(day: Int) = LocalDate.of(2026, 10, day)   // Oct 5 2026 is a Monday

class HabitTests {
    @Test fun streakCountsBackFromToday() {
        val h = Habit(name = "Read"); listOf(3, 4, 5).forEach { h.toggle(d(it)) }
        assertEquals(3, h.streak(d(5)))
    }

    @Test fun streakSurvivesUntilTodayIsDone() {
        val h = Habit(name = "Walk"); listOf(3, 4).forEach { h.toggle(d(it)) }
        assertEquals(2, h.streak(d(5)))
        assertEquals(0, h.streak(d(6))) // a missed day breaks it
    }

    @Test fun toggleTwiceUndoes() {
        val h = Habit(name = "Stretch"); h.toggle(d(5)); h.toggle(d(5))
        assertFalse(h.isDone(d(5)))
    }

    @Test fun daysOffDontBreakAStreak() {
        val h = Habit(name = "Run", schedule = Schedule.weekdays); (5..9).forEach { h.toggle(d(it)) }
        assertEquals(5, h.streak(d(11)))
        assertEquals(5, h.streak(d(12)))
    }

    @Test fun oneMissAWeekCanBeForgiven() {
        val h = Habit(name = "Read", allowsSkip = true); listOf(5, 6, 8, 9).forEach { h.toggle(d(it)) }
        assertEquals(4, h.streak(d(9)))
        h.allowsSkip = false
        assertEquals(2, h.streak(d(9)))
        val twice = Habit(name = "Read", allowsSkip = true); listOf(5, 8, 9).forEach { twice.toggle(d(it)) }
        assertEquals(2, twice.streak(d(9)))
    }

    @Test fun countedHabitsFillUpThenReset() {
        val h = Habit(name = "Water", target = 3)
        h.toggle(d(5)); h.toggle(d(5))
        assertEquals(2, h.count(d(5))); assertFalse(h.isDone(d(5)))
        h.toggle(d(5)); assertTrue(h.isDone(d(5)))
        h.decrement(d(5))
        assertEquals(2, h.count(d(5))); assertFalse(h.isDone(d(5)))
    }

    @Test fun weeklyHabitsStreakInWeeks() {
        val h = Habit(name = "Gym", schedule = Schedule.Weekly(2)); listOf(5, 8, 13, 15, 20).forEach { h.toggle(d(it)) }
        assertEquals(2, h.streak(d(21)))
        h.toggle(d(22))
        assertEquals(3, h.streak(d(22)))
    }

    @Test fun skippedDaysAreDaysOffNotMisses() {
        val h = Habit(name = "Read"); listOf(5, 6, 8).forEach { h.toggle(d(it)) }
        h.toggleSkip(d(7))
        assertTrue(h.isSkipped(d(7)))
        assertEquals(3, h.streak(d(8)))
        assertEquals(1, h.skipsLeft(d(8)))
        h.toggleSkip(d(1)); h.toggleSkip(d(2)) // only two a month
        assertEquals(0, h.skipsLeft(d(8)))
    }

    @Test fun comebackAfterOneMiss() {
        val h = Habit(name = "Read"); listOf(3, 4).forEach { h.toggle(d(it)) }
        assertTrue(h.needsComeback(d(6))) // missed the 5th, due today
        h.toggle(d(5)); assertFalse(h.needsComeback(d(6)))
    }

    @Test fun longestStreakKeepsTheBestRun() {
        val h = Habit(name = "Read"); listOf(1, 2, 3, 4, 7, 8).forEach { h.toggle(d(it)) }
        assertEquals(4, h.longestStreak(d(8)))
        assertEquals(2, h.streak(d(8)))
    }

    @Test fun monthRate() {
        val h = Habit(name = "Read", createdAt = d(1)); listOf(1, 2, 3).forEach { h.toggle(d(it)) }
        assertEquals(1.0, h.monthRate(d(4))!!, 0.001)  // today only counts once it's done
        assertEquals(0.75, h.monthRate(d(5))!!, 0.001) // 3 of the 4 finished days
    }

    @Test fun cueReadsAsASentence() {
        assertEquals("After I get into bed", Habit(name = "Read", cue = "I get into bed").cueText)
        assertEquals("When I wake up", Habit(name = "Read", cue = "When I wake up").cueText)
        assertNull(Habit(name = "Read", cue = "  ").cueText)
    }

    @Test fun savingAndLoadingKeepsEverything() {
        val h = Habit(name = "Water", target = 8, schedule = Schedule.Days(setOf(2, 4)), cue = "coffee", allowsSkip = true, createdAt = d(1))
        h.toggle(d(5)); h.toggleSkip(d(7))
        val back = Habit.listFromJson(Habit.listToJson(listOf(h))).single()
        assertEquals("Water", back.name); assertEquals(8, back.target); assertEquals(Schedule.Days(setOf(2, 4)), back.schedule)
        assertEquals(1, back.count(d(5))); assertTrue(back.isSkipped(d(7))); assertEquals(d(1), back.createdAt); assertTrue(back.allowsSkip)
    }

    @Test fun oldSavedHabitsStillLoad() {
        val h = Habit.listFromJson("""[{"id":"7E7B","name":"Read","completions":["2026-10-05"]}]""").single()
        assertEquals("Read", h.name); assertEquals(Schedule.Daily, h.schedule); assertEquals(1, h.target); assertFalse(h.isArchived)
        assertTrue(h.isDone(d(5)))
    }

    @Test fun scheduleLabels() {
        assertEquals("Weekdays", Schedule.weekdays.label); assertEquals("Weekends", Schedule.Days(setOf(1, 7)).label)
        assertEquals("Mon, Wed", Schedule.Days(setOf(2, 4)).label); assertEquals("3× a week", Schedule.Weekly(3).label)
        assertEquals(2, DayKey.weekday(d(5))); assertEquals(1, DayKey.weekday(d(4)))
    }
}

class TodoTests {
    private val midnight = 1_000_000L

    @Test fun finishedTodosClearAtMidnight() {
        val items = listOf(TodoItem(title = "Email"), TodoItem(title = "Groceries", completedAt = midnight + 5), TodoItem(title = "Laundry", completedAt = midnight - 5))
        assertEquals(listOf("Email", "Groceries"), Todos.clearingFinished(items, midnight + 100, midnight).map { it.title })
        assertEquals(listOf("Email"), Todos.clearingFinished(items, midnight + 90_000_000, midnight + 86_400_000).map { it.title })
    }

    @Test fun openTodosComeFirst() {
        val items = listOf(TodoItem(title = "A", completedAt = 1), TodoItem(title = "B"), TodoItem(title = "C"))
        assertEquals(listOf("B", "C", "A"), Todos.ordered(items).map { it.title })
    }

    @Test fun roundTrips() {
        val back = Todos.fromJson(Todos.toJson(listOf(TodoItem(title = "A", completedAt = 5, isSomeday = true), TodoItem(title = "B"))))
        assertEquals(listOf("A", "B"), back.map { it.title }); assertEquals(5L, back[0].completedAt); assertTrue(back[0].isSomeday)
        assertNull(back[1].completedAt)
        assertFalse(Todos.fromJson("""[{"id":"x","title":"Email"}]""").single().isSomeday)
    }
}

class ProgressTests {
    @Test fun periodFractions() {
        assertEquals(0.0, TimeProgress.year(LocalDate.of(2026, 1, 1)), 0.0)
        assertEquals(181 / 365.0, TimeProgress.year(LocalDate.of(2026, 7, 1)), 0.001)
        assertEquals(0.0, TimeProgress.week(LocalDate.of(2026, 10, 4)), 0.0) // Sunday starts the week
        assertEquals(1 / 7.0, TimeProgress.week(d(5)), 0.0001)
        assertEquals(4 / 31.0, TimeProgress.month(d(5)), 0.0001)
    }

    @Test fun lifeProgress() {
        val now = LocalDate.of(2026, 10, 5)
        val life = LifeProgress(LocalDate.of(1990, 10, 5), Sex.Unspecified.lifeExpectancy)
        assertEquals(36, life.age(now))
        assertEquals(36.0 / 78.4, life.fraction(now), 0.002)
        val lived = life.breakdown(false, now)
        assertEquals(36, lived.years); assertFalse(lived.isExtraTime)
        val left = life.breakdown(true, now)
        assertEquals(42, left.years); assertTrue(left.weeks in 2150..2250)
        val old = LifeProgress(LocalDate.of(1900, 1, 1), 78.4)
        assertTrue(old.isInExtraTime(now)); assertEquals(1.0, old.fraction(now), 0.0); assertTrue(old.breakdown(true, now).isExtraTime)
    }

    @Test fun timeSavedUsesTypicalVisits() {
        assertEquals(7, TimeSaved.minutes("YouTube")); assertEquals(3, TimeSaved.minutes("Whatever"))
        assertEquals(5, TimeSaved.minutes(null, 5))
        assertEquals("45 min", TimeSaved.text(45)); assertEquals("1.5 hours", TimeSaved.text(90))
    }
}

class LauncherTests {
    private val apps = listOf("Maps", "Gmail", "Camera", "Messages", "Google Maps", "Music", "Notes")

    @Test fun startsWithComesFirst() {
        assertEquals(listOf("Maps", "Messages", "Music", "Google Maps", "Gmail", "Camera"), AppSearch.rank(apps, "m") { it })
    }

    @Test fun wordStartsBeforeLooseMatches() {
        assertEquals(listOf("Maps", "Google Maps"), AppSearch.rank(apps, "maps") { it })
    }

    @Test fun lettersInOrderStillMatch() {
        assertEquals("Messages", AppSearch.rank(apps, "msg") { it }.first())
        assertTrue(AppSearch.rank(apps, "zzz") { it }.isEmpty())
    }

    @Test fun emptyQueryKeepsEverything() {
        assertEquals(apps, AppSearch.rank(apps, "  ") { it })
    }

    @Test fun weeklyDotsStayInRange() {
        assertEquals(1, weekOfYear(LocalDate.of(2026, 1, 1)))
        assertEquals(51, weekOfYear(LocalDate.of(2026, 12, 20)))
        assertEquals(52, weekOfYear(LocalDate.of(2026, 12, 31)))
    }

    private fun lin(c: Long): Double { val v = c / 255.0; return if (v <= 0.03928) v / 12.92 else Math.pow((v + 0.055) / 1.055, 2.4) }
    private fun lum(c: Long) = 0.2126 * lin((c shr 16) and 0xFF) + 0.7152 * lin((c shr 8) and 0xFF) + 0.0722 * lin(c and 0xFF)
    private fun contrast(a: Long, b: Long): Double { val x = lum(a); val y = lum(b); return (maxOf(x, y) + 0.05) / (minOf(x, y) + 0.05) }

    @Test fun everyThemeIsReadable() {
        ThemeId.values().forEach { t ->
            assertTrue("${t.label} text", contrast(t.fg, t.bg) >= 7.0)
            assertTrue("${t.label} muted", contrast(t.muted, t.bg) >= 4.5)
            assertTrue("${t.label} muted on surface", contrast(t.muted, t.surface) >= 3.9)
            assertTrue("${t.label} accent", contrast(t.accent, t.bg) >= 4.5)
            assertEquals(t.label, t.dark, lum(t.bg) < 0.5)
        }
        assertEquals(ThemeId.TokyoNight, ThemeId.from("nope"))
    }
}

class HabitEditTests {
    @Test fun editingInPlaceKeepsHistory() {
        val h = Habit(name = "Read"); listOf(3, 4, 5).forEach { h.toggle(d(it)) }
        h.name = "Read 20 pages"; h.schedule = Schedule.Days(setOf(2, 4, 6)); h.target = 1; h.allowsSkip = true
        assertEquals(3, h.completions.size)
        assertEquals("Mon, Wed, Fri", h.schedule.label)
        assertTrue(Habit.listFromJson(Habit.listToJson(listOf(h))).single().allowsSkip)
    }

    @Test fun changingToWeeklyChangesTheStreakUnit() {
        val h = Habit(name = "Gym"); listOf(5, 8, 13, 15).forEach { h.toggle(d(it)) }
        h.schedule = Schedule.Weekly(2)
        assertEquals(2, h.streak(d(16)))
        assertEquals("2 weeks", h.streakText(d(16)))
    }
}

class StreakRuleTests {
    @Test fun aDoneDayOffScheduleStillCounts() {
        // Weekdays only; done Fri the 9th and (a bonus) Sun the 11th.
        val h = Habit(name = "Run", schedule = Schedule.weekdays); listOf(8, 9, 11).forEach { h.toggle(d(it)) }
        assertEquals(3, h.streak(d(11)))
        assertEquals(3, h.longestStreak(d(11)))
    }

    @Test fun anUndoneDayOffDoesNotBreakIt() {
        val h = Habit(name = "Run", schedule = Schedule.weekdays); listOf(8, 9).forEach { h.toggle(d(it)) }
        assertEquals(2, h.streak(d(11))) // Sunday, not due, not done
    }
}

class PinnedOrderTests {
    private val l = listOf("a", "b", "c")
    @Test fun movesUpAndDown() {
        assertEquals(listOf("b", "a", "c"), movePinned(l, "b", -1))
        assertEquals(listOf("a", "c", "b"), movePinned(l, "b", 1))
    }
    @Test fun staysPutAtTheEdgesOrWhenMissing() {
        assertEquals(l, movePinned(l, "a", -1))
        assertEquals(l, movePinned(l, "c", 1))
        assertEquals(l, movePinned(l, "zzz", 1))
    }
}

class LifeBreakdownTests {
    private val born = java.time.LocalDate.of(1990, 1, 1)
    private val life = LifeProgress(born, 80.0)
    private val now = java.time.LocalDate.of(2026, 1, 1)

    @Test fun unitsAreConsistentWithEachOther() {
        val days = life.amount(LifeUnit.Days, true, now)
        assertEquals(days * 24, life.amount(LifeUnit.Hours, true, now), 0.001)
        assertEquals(days / 7, life.amount(LifeUnit.Weeks, true, now), 0.001)
        assertEquals(days / 365.2425, life.amount(LifeUnit.Years, true, now), 0.001)
    }

    @Test fun livedPlusLeftIsTheWholeLife() {
        val total = life.amount(LifeUnit.Days, false, now) + life.amount(LifeUnit.Days, true, now)
        assertEquals((80.0 * 365.2425).toLong().toDouble(), total, 1.0)
    }

    @Test fun pastTheAverageCountsExtraTime() {
        val old = java.time.LocalDate.of(2080, 1, 1)
        assertTrue(life.isInExtraTime(old))
        assertTrue(life.amount(LifeUnit.Years, true, old) > 0.0)
    }

    @Test fun formatsForReading() {
        assertEquals("38.9", LifeUnit.Years.format(38.94, java.util.Locale.US))
        assertEquals("14,230", LifeUnit.Days.format(14229.6, java.util.Locale.US))
        assertEquals(LifeUnit.Years, LifeUnit.from("nope"))
        assertEquals(LifeUnit.Hours, LifeUnit.from("Hours"))
    }
}
