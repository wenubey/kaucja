package com.wenubey.dzialomat.core.designsystem

import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.graphics.Color

/** The Automacik palette from design-mockups/3-automacik.html: night navy with a sun-yellow accent. */
object AutomacikColors {
    val Night = Color(0xFF14213D)
    val Night2 = Color(0xFF1E2F55)
    val Deep = Color(0xFF0B1224)
    val Chalk = Color(0xFFF4F1EA)
    val Muted = Color(0xFFB9C2D6)
    val Sun = Color(0xFFFFC93C)
    val InputBorder = Color(0xFF33456F)
}

internal val KaucjaDarkColors = darkColorScheme(
    primary = AutomacikColors.Sun,
    onPrimary = AutomacikColors.Night,
    background = AutomacikColors.Night,
    onBackground = AutomacikColors.Chalk,
    surface = AutomacikColors.Night,
    onSurface = AutomacikColors.Chalk,
    surfaceContainer = AutomacikColors.Night2,
    onSurfaceVariant = AutomacikColors.Muted,
    outline = AutomacikColors.InputBorder,
)
