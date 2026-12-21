package com.mpbunce.ebb.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/** Midnight in the dark, Paper in the light: plain colours, no decoration. */
@Composable
fun EbbTheme(content: @Composable () -> Unit) {
    val scheme = if (isSystemInDarkTheme()) {
        darkColorScheme(
            primary = Color(0xFF8FD0D3), onPrimary = Color(0xFF00363A), background = Color(0xFF0B0D10), surface = Color(0xFF14181C),
            onBackground = Color(0xFFE6E8EA), onSurface = Color(0xFFE6E8EA), surfaceVariant = Color(0xFF232A30), onSurfaceVariant = Color(0xFF8E979E),
            secondaryContainer = Color(0xFF1F3A3C), onSecondaryContainer = Color(0xFFCDEEF0),
        )
    } else {
        lightColorScheme(
            primary = Color(0xFF2F6F73), onPrimary = Color.White, background = Color(0xFFF6F3EC), surface = Color(0xFFFFFFFF),
            onBackground = Color(0xFF1B1B1B), onSurface = Color(0xFF1B1B1B), surfaceVariant = Color(0xFFE6E1D6), onSurfaceVariant = Color(0xFF6B675E),
            secondaryContainer = Color(0xFFCFE6E7), onSecondaryContainer = Color(0xFF0E3437),
        )
    }
    MaterialTheme(colorScheme = scheme) { Surface(color = MaterialTheme.colorScheme.background, content = content) }
}

@Composable
fun Caption(text: String, modifier: Modifier = Modifier) =
    Text(text, modifier, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun Label(text: String, modifier: Modifier = Modifier) =
    Text(text.uppercase(), modifier.padding(top = 20.dp, bottom = 6.dp), style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)

@Composable
fun Bar(fraction: Double, modifier: Modifier = Modifier) {
    Box(modifier.fillMaxWidth().height(4.dp).clip(RoundedCornerShape(2.dp)).background(MaterialTheme.colorScheme.surfaceVariant)) {
        Box(Modifier.fillMaxWidth(fraction.coerceIn(0.0, 1.0).toFloat()).fillMaxHeight().background(MaterialTheme.colorScheme.primary))
    }
}

@Composable
fun TextAction(text: String, onClick: () -> Unit, modifier: Modifier = Modifier) =
    Text(text, modifier.clip(RoundedCornerShape(8.dp)).clickable(onClick = onClick).padding(horizontal = 10.dp, vertical = 10.dp),
        style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.primary)

@Composable
fun <T> Chips(options: List<T>, selected: T?, label: (T) -> String, onSelect: (T) -> Unit) {
    @OptIn(ExperimentalMaterial3Api::class)
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        options.forEach { o -> FilterChip(selected = o == selected, onClick = { onSelect(o) }, label = { Text(label(o)) }) }
    }
}
