package com.wenubey.dzialomat.core.designsystem

import androidx.compose.material3.Typography
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import com.wenubey.dzialomat.core.designsystem.generated.resources.Res
import com.wenubey.dzialomat.core.designsystem.generated.resources.familjen_grotesk_bold
import com.wenubey.dzialomat.core.designsystem.generated.resources.familjen_grotesk_regular
import com.wenubey.dzialomat.core.designsystem.generated.resources.familjen_grotesk_semibold
import com.wenubey.dzialomat.core.designsystem.generated.resources.vt323_regular
import org.jetbrains.compose.resources.Font

/** Familjen Grotesk, the Automacik text face. Resource fonts load in composition, so this is a function. */
@Composable
fun familjenGrotesk(): FontFamily = FontFamily(
    Font(Res.font.familjen_grotesk_regular, FontWeight.Normal),
    Font(Res.font.familjen_grotesk_semibold, FontWeight.SemiBold),
    Font(Res.font.familjen_grotesk_bold, FontWeight.Bold),
)

/** VT323, the pixel face of the machines' LED displays. */
@Composable
fun vt323(): FontFamily = FontFamily(Font(Res.font.vt323_regular))

private val base = Typography()

private fun TextStyle.withFont(family: FontFamily, weight: FontWeight) =
    copy(fontFamily = family, fontWeight = weight)

/** Every Material 3 slot in Familjen Grotesk: bold display, headline and label, semibold titles, regular body. */
@Composable
internal fun kaucjaTypography(): Typography {
    val family = familjenGrotesk()
    return remember(family) {
        Typography(
            displayLarge = base.displayLarge.withFont(family, FontWeight.Bold),
            displayMedium = base.displayMedium.withFont(family, FontWeight.Bold),
            displaySmall = base.displaySmall.withFont(family, FontWeight.Bold),
            headlineLarge = base.headlineLarge.withFont(family, FontWeight.Bold),
            headlineMedium = base.headlineMedium.withFont(family, FontWeight.Bold),
            headlineSmall = base.headlineSmall.withFont(family, FontWeight.Bold),
            titleLarge = base.titleLarge.withFont(family, FontWeight.SemiBold),
            titleMedium = base.titleMedium.withFont(family, FontWeight.SemiBold),
            titleSmall = base.titleSmall.withFont(family, FontWeight.SemiBold),
            bodyLarge = base.bodyLarge.withFont(family, FontWeight.Normal),
            bodyMedium = base.bodyMedium.withFont(family, FontWeight.Normal),
            bodySmall = base.bodySmall.withFont(family, FontWeight.Normal),
            labelLarge = base.labelLarge.withFont(family, FontWeight.Bold),
            labelMedium = base.labelMedium.withFont(family, FontWeight.Bold),
            labelSmall = base.labelSmall.withFont(family, FontWeight.Bold),
        )
    }
}
