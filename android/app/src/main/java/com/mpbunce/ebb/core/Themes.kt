package com.mpbunce.ebb.core

import java.time.LocalDate

/** Terminal-style palettes (the ones Omarchy ships, plus a light Paper). Colours are ARGB. */
enum class ThemeId(val label: String, val dark: Boolean, val bg: Long, val fg: Long, val muted: Long, val accent: Long, val surface: Long) {
    TokyoNight("Tokyo Night", true, 0xFF1A1B26, 0xFFC0CAF5, 0xFF7C86B0, 0xFF7AA2F7, 0xFF24283B),
    Gruvbox("Gruvbox", true, 0xFF282828, 0xFFEBDBB2, 0xFFA69682, 0xFFFABD2F, 0xFF3C3836),
    Catppuccin("Catppuccin", true, 0xFF1E1E2E, 0xFFCDD6F4, 0xFF8B91A9, 0xFFCBA6F7, 0xFF313244),
    Nord("Nord", true, 0xFF2E3440, 0xFFD8DEE9, 0xFF9BA4B9, 0xFF88C0D0, 0xFF3B4252),
    RosePine("Rosé Pine", true, 0xFF191724, 0xFFE0DEF4, 0xFF84809B, 0xFFEBBCBA, 0xFF26233A),
    Paper("Paper", false, 0xFFF6F3EC, 0xFF1B1B1B, 0xFF6B675E, 0xFF2F6F73, 0xFFE6E1D6);

    companion object {
        fun from(name: String?): ThemeId = values().firstOrNull { it.name == name } ?: TokyoNight
    }
}

/** Finds apps as you type: names that start with it, then words that do, then anywhere, then loose letters in order. */
/** Moves one pinned app up (-1) or down (+1), staying inside the list. */
fun movePinned(list: List<String>, pkg: String, delta: Int): List<String> {
    val i = list.indexOf(pkg)
    val j = i + delta
    if (i < 0 || j !in list.indices) return list
    return list.toMutableList().also { it[i] = it[j]; it[j] = pkg }
}

object AppSearch {
    fun <T> rank(items: List<T>, query: String, label: (T) -> String): List<T> {
        val q = query.trim().lowercase()
        if (q.isEmpty()) return items
        fun inOrder(s: String): Boolean { var i = 0; for (c in s) if (i < q.length && c == q[i]) i++; return i == q.length }
        fun score(l: String): Int? {
            val s = l.lowercase()
            return when {
                s.startsWith(q) -> 0
                s.split(' ', '-', '.').any { it.startsWith(q) } -> 1
                s.contains(q) -> 2
                inOrder(s) -> 3
                else -> null
            }
        }
        return items.mapNotNull { i -> score(label(i))?.let { i to it } }.sortedBy { it.second }.map { it.first }
    }
}

/** Which of the year's 52 weekly dots today falls on (1..52). */
fun weekOfYear(d: LocalDate): Int = minOf(52, (d.dayOfYear - 1) / 7 + 1)
