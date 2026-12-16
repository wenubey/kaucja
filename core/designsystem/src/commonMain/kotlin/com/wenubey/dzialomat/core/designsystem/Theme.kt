package com.wenubey.dzialomat.core.designsystem

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable

/** The Automacik theme. Kaucja is dark only for now; a light variant comes with the polish phase. */
@Composable
fun KaucjaTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = KaucjaDarkColors, typography = kaucjaTypography(), content = content)
}
