package com.aaiddan.workcal

import androidx.compose.ui.graphics.Color

fun hex(value: String, alpha: Float = 1f): Color {
    val clean = value.trim().removePrefix("#")
    val rgb = clean.toLongOrNull(16) ?: 0L
    return Color(
        red = ((rgb shr 16) and 0xFF).toInt(),
        green = ((rgb shr 8) and 0xFF).toInt(),
        blue = (rgb and 0xFF).toInt(),
        alpha = (alpha * 255).toInt(),
    )
}

object Palette {
    val blue = hex("0a84ff")
    val indigo = hex("5e5ce6")
    val red = hex("ff3b30")
    val yellow = hex("FFD60A")
    val teal = hex("5AC8FA")
    val green = hex("34c759")
}

/** Mirrors AppTheme from the iOS app. */
class AppColors(val isLight: Boolean, workHex: String) {
    val work: Color = hex(workHex)

    val bgPrimary = if (isLight) hex("f2f2f7") else hex("111118")
    val bgSecondary = if (isLight) hex("ffffff") else hex("0d0d1a")
    val bgCard = if (isLight) hex("ffffff") else hex("1e1e35")
    val bgCell = if (isLight) hex("e8e8ed") else Color.White.copy(alpha = 0.04f)
    val bgHeader = if (isLight) hex("f2f2f7") else Color.White.copy(alpha = 0.03f)
    val textPrimary = if (isLight) Color.Black else Color.White
    val textSecondary = if (isLight) hex("3c3c43", 0.6f) else Color.White.copy(alpha = 0.4f)
    val textMuted = if (isLight) hex("3c3c43", 0.4f) else Color.White.copy(alpha = 0.25f)
    val border = if (isLight) hex("3c3c43", 0.15f) else Color.White.copy(alpha = 0.08f)
    val buttonBg = if (isLight) hex("3c3c43", 0.1f) else Color.White.copy(alpha = 0.08f)
}

val workColorOptions = listOf(
    "Green" to "34c759",
    "Blue" to "0a84ff",
    "Purple" to "bf5af2",
    "Orange" to "ff9f0a",
    "Pink" to "ff375f",
    "Teal" to "5ac8fa",
    "Yellow" to "ffd60a",
    "Red" to "ff453a",
)
