package com.mpbunce.ebb.ui

import android.app.Activity
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.Alignment
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.view.WindowCompat
import com.mpbunce.ebb.core.ThemeId

private fun TextStyle.m() = copy(fontFamily = FontFamily.Monospace)

private fun monoTypography(): Typography {
    val d = Typography()
    return Typography(
        d.displayLarge.m(), d.displayMedium.m(), d.displaySmall.m(), d.headlineLarge.m(), d.headlineMedium.m(), d.headlineSmall.m(),
        d.titleLarge.m(), d.titleMedium.m(), d.titleSmall.m(), d.bodyLarge.m(), d.bodyMedium.m(), d.bodySmall.m(),
        d.labelLarge.m(), d.labelMedium.m(), d.labelSmall.m(),
    )
}

/** A terminal palette applied to the whole app: monospace type, flat surfaces, one accent. */
@Composable
fun EbbTheme(theme: ThemeId, content: @Composable () -> Unit) {
    val bg = Color(theme.bg); val fg = Color(theme.fg); val mu = Color(theme.muted); val ac = Color(theme.accent); val sf = Color(theme.surface)
    val scheme = if (theme.dark) {
        darkColorScheme(primary = ac, onPrimary = bg, background = bg, onBackground = fg, surface = sf, onSurface = fg, surfaceVariant = sf,
            onSurfaceVariant = mu, secondaryContainer = ac.copy(alpha = 0.28f), onSecondaryContainer = fg, outline = mu, outlineVariant = sf, surfaceTint = sf)
    } else {
        lightColorScheme(primary = ac, onPrimary = bg, background = bg, onBackground = fg, surface = sf, onSurface = fg, surfaceVariant = sf,
            onSurfaceVariant = mu, secondaryContainer = ac.copy(alpha = 0.28f), onSecondaryContainer = fg, outline = mu, outlineVariant = sf, surfaceTint = sf)
    }
    val view = LocalView.current
    if (!view.isInEditMode) SideEffect {
        val window = (view.context as? Activity)?.window ?: return@SideEffect
        val c = WindowCompat.getInsetsController(window, view)
        c.isAppearanceLightStatusBars = !theme.dark
        c.isAppearanceLightNavigationBars = !theme.dark
    }
    MaterialTheme(colorScheme = scheme, typography = monoTypography()) { Surface(color = bg, content = content) }
}

@Composable
fun Caption(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun Label(text: String, modifier: Modifier = Modifier) =
    Text(text.lowercase(), modifier.padding(top = 20.dp, bottom = 6.dp), style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun Bar(fraction: Double, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(2.dp).background(MaterialTheme.colorScheme.surfaceVariant)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat()).fillMaxHeight().background(MaterialTheme.colorScheme.primary))
    }
}

@Composable
fun TextAction(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) =
    Text(text, modifier.clip(RoundedCornerShape(6.dp)).clickable(onClick = onClick).padding(horizontal = 8.dp, vertical = 10.dp),
        style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)

@Composable
fun <T> Chips(options: List<T>, selected: T?, label: (T) -> String, onSelect: (T) -> Unit) {
    @OptIn(ExperimentalMaterial3Api::class)
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { o -> FilterChip(selected = o == selected, onClick = { onSelect(o) }, label = { Text(label(o)) }) }
    }
}

/** A row of plain-text choices, the selected one in accent and brackets, like the status line. */
@Composable
fun <T> TextChoice(options: List<T>, selected: T, label: (T) -> String, onSelect: (T) -> Unit, modifier: Modifier = Modifier) {
    Row(modifier.offset(x = (-8).dp), verticalAlignment = Alignment.CenterVertically) {
        options.forEach { o ->
            val on = o == selected
            Text(if (on) "[" + label(o) + "]" else label(o),
                Modifier.clip(RoundedCornerShape(6.dp)).clickable { onSelect(o) }.padding(horizontal = 8.dp, vertical = 6.dp),
                color = if (on) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant, fontSize = 13.sp)
        }
    }
}
