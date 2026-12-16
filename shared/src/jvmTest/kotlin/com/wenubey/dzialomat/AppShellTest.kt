package com.wenubey.dzialomat

import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.ExperimentalTestApi
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.v2.runComposeUiTest
import androidx.compose.ui.unit.dp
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
}
