package com.wenubey.dzialomat

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.getBoundsInRoot
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.v2.runComposeUiTest
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.height
import androidx.compose.ui.unit.sp
import androidx.compose.ui.unit.width
import com.wenubey.dzialomat.shared.generated.resources.Res
import com.wenubey.dzialomat.shared.generated.resources.screen_automaty_placeholder
import com.wenubey.dzialomat.shared.generated.resources.screen_skarga_placeholder
import com.wenubey.dzialomat.shared.generated.resources.screen_sloik_placeholder
import com.wenubey.dzialomat.shared.generated.resources.tab_automaty
import com.wenubey.dzialomat.shared.generated.resources.tab_skarga
import com.wenubey.dzialomat.shared.generated.resources.tab_sloik
import kotlinx.coroutines.runBlocking
import org.jetbrains.compose.resources.getString
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

@OptIn(ExperimentalTestApi::class)
class AppShellTest {

    // Resolved from resources, so the test passes whatever the JVM locale is.
    private val automaty = runBlocking { getString(Res.string.tab_automaty) }
    private val sloik = runBlocking { getString(Res.string.tab_sloik) }
    private val skarga = runBlocking { getString(Res.string.tab_skarga) }
    private val automatyPlaceholder = runBlocking { getString(Res.string.screen_automaty_placeholder) }
    private val sloikPlaceholder = runBlocking { getString(Res.string.screen_sloik_placeholder) }
    private val skargaPlaceholder = runBlocking { getString(Res.string.screen_skarga_placeholder) }

    @Test
    fun startsOnAutomaty() = runComposeUiTest {
        setContent { App() }

        onNodeWithText(automaty).assertIsSelected()
        onNodeWithText(sloik).assertIsNotSelected()
        onNodeWithText(skarga).assertIsNotSelected()
        onNodeWithText(automatyPlaceholder).assertIsDisplayed()
    }

    @Test
    fun switchesTabs() = runComposeUiTest {
        setContent { App() }

        onNodeWithText(sloik).performClick()
        onNodeWithText(sloik).assertIsSelected()
        onNodeWithText(automaty).assertIsNotSelected()
        onNodeWithText(sloikPlaceholder).assertIsDisplayed()
        onNodeWithText(automatyPlaceholder).assertDoesNotExist()

        onNodeWithText(skarga).performClick()
        onNodeWithText(skarga).assertIsSelected()
        onNodeWithText(sloik).assertIsNotSelected()
        onNodeWithText(skargaPlaceholder).assertIsDisplayed()
        onNodeWithText(sloikPlaceholder).assertDoesNotExist()
    }

    @Test
    fun tabsAreAtLeast44dp() = runComposeUiTest {
        setContent { App() }

        listOf(automaty, sloik, skarga).forEach { label ->
            onNodeWithText(label).assertHeightIsAtLeast(44.dp).assertWidthIsAtLeast(44.dp)
        }
    }

    @Test
    fun tabsHaveTabRole() = runComposeUiTest {
        setContent { App() }

        listOf(automaty, sloik, skarga).forEach { label ->
            onNodeWithText(label).assert(SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab))
        }
    }

    @Test
    fun tabsKeepTheirSizeAtDefaultFontScale() = runComposeUiTest {
        setContent { Phone(width = 360.dp, fontScale = 1f) { App() } }

        listOf(automaty, sloik, skarga).forEach { label ->
            val tab = onNodeWithText(label).getBoundsInRoot()
            assertTrue(tab.width >= 96.dp && tab.height >= 52.dp, "$label tab $tab is under 96 x 52 dp")
            val layout = onNodeWithText(label, useUnmergedTree = true).textLayout()
            assertEquals(1, layout.lineCount, "$label line count")
            assertEquals(layout.widthAt(14.sp), layout.drawnWidth, 0.5f, "$label is drawn under 14 sp")
        }
    }

    // 200 % font scale on a 360 dp phone: the labels no longer fit at full size.
    @Test
    fun tabsShareANarrowScreenAtDoubleFontScale() = runComposeUiTest {
        setContent { Phone(width = 360.dp, fontScale = 2f) { App() } }

        val screen = onNodeWithTag(PHONE).getBoundsInRoot()
        val tabs = listOf(automaty, sloik, skarga).map { label -> onNodeWithText(label).getBoundsInRoot() }
        tabs.forEach { tab ->
            assertTrue(tab.left >= screen.left && tab.right <= screen.right, "tab $tab leaves the screen $screen")
            assertTrue(tab.width >= 44.dp && tab.height >= 44.dp, "tab $tab is under 44 dp")
        }
        val widths = tabs.map { tab -> tab.width }
        assertTrue(widths.max() - widths.min() <= 1.dp, "the tabs do not share the bar equally: $widths")
        listOf(automaty, sloik, skarga).forEach { label ->
            val layout = onNodeWithText(label, useUnmergedTree = true).textLayout()
            assertEquals(1, layout.lineCount, "$label wraps")
            assertFalse(layout.isLineEllipsized(0), "$label is cut short")
            val defaultSize = with(layout.layoutInput.density) { 14.dp.toSp() }
            assertTrue(layout.drawnWidth >= layout.widthAt(defaultSize) - 0.5f, "$label is drawn under 14 dp")
        }
    }

    /** A phone screen [width] wide whose user picked [fontScale] in the system settings. */
    @Composable
    private fun Phone(width: Dp, fontScale: Float, content: @Composable () -> Unit) {
        val density = LocalDensity.current
        CompositionLocalProvider(LocalDensity provides Density(density.density, fontScale)) {
            Box(Modifier.width(width).testTag(PHONE)) { content() }
        }
    }

    // The layout a Text reports keeps its requested style, so the size it is drawn at shows only in its
    // paragraph: drawnWidth is the label's one-line width as drawn, widthAt the same at a given size.
    private fun SemanticsNodeInteraction.textLayout(): TextLayoutResult {
        val layouts = mutableListOf<TextLayoutResult>()
        fetchSemanticsNode().config[SemanticsActions.GetTextLayoutResult].action?.invoke(layouts)
        return layouts.single()
    }

    private val TextLayoutResult.drawnWidth: Float
        get() = multiParagraph.intrinsics.maxIntrinsicWidth

    private fun TextLayoutResult.widthAt(fontSize: TextUnit): Float {
        val input = layoutInput
        return TextMeasurer(input.fontFamilyResolver, input.density, input.layoutDirection)
            .measure(input.text, input.style.copy(fontSize = fontSize), softWrap = false)
            .multiParagraph.intrinsics.maxIntrinsicWidth
    }

    private companion object {
        const val PHONE = "phone"
    }
}
