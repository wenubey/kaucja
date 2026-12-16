package com.wenubey.dzialomat

import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.navigation.NavDestination.Companion.hasRoute
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import com.wenubey.dzialomat.core.designsystem.KaucjaTheme
import com.wenubey.dzialomat.core.designsystem.PillTabBar
import com.wenubey.dzialomat.shared.generated.resources.Res
import com.wenubey.dzialomat.shared.generated.resources.screen_automaty_placeholder
import com.wenubey.dzialomat.shared.generated.resources.screen_skarga_placeholder
import com.wenubey.dzialomat.shared.generated.resources.screen_sloik_placeholder
import com.wenubey.dzialomat.shared.generated.resources.tab_automaty
import com.wenubey.dzialomat.shared.generated.resources.tab_skarga
import com.wenubey.dzialomat.shared.generated.resources.tab_sloik
import kotlinx.serialization.Serializable
import org.jetbrains.compose.resources.StringResource
import org.jetbrains.compose.resources.stringResource
import kotlin.reflect.KClass

@Serializable data object AutomatyDestination
@Serializable data object SloikDestination
@Serializable data object SkargaDestination

private class Tab(val destination: Any, val route: KClass<*>, val label: StringResource)

private val tabs = listOf(
    Tab(AutomatyDestination, AutomatyDestination::class, Res.string.tab_automaty),
    Tab(SloikDestination, SloikDestination::class, Res.string.tab_sloik),
    Tab(SkargaDestination, SkargaDestination::class, Res.string.tab_skarga),
)

/** The whole app UI, shared by Android and iOS: the Automacik shell with its three tabs. */
@Composable
fun App() {
    KaucjaTheme {
        val navController = rememberNavController()
        val entry by navController.currentBackStackEntryAsState()
        val selected = tabs.indexOfFirst { tab -> entry?.destination?.hasRoute(tab.route) == true }.coerceAtLeast(0)

        Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
            // Tabs switch instantly: no transition, so there is no motion to reduce.
            NavHost(
                navController,
                startDestination = AutomatyDestination,
                enterTransition = { EnterTransition.None },
                exitTransition = { ExitTransition.None },
                popEnterTransition = { EnterTransition.None },
                popExitTransition = { ExitTransition.None },
            ) {
                composable<AutomatyDestination> { TabPlaceholder(Res.string.screen_automaty_placeholder) }
                composable<SloikDestination> { TabPlaceholder(Res.string.screen_sloik_placeholder) }
                composable<SkargaDestination> { TabPlaceholder(Res.string.screen_skarga_placeholder) }
            }
            PillTabBar(
                labels = tabs.map { tab -> stringResource(tab.label) },
                selected = selected,
                onSelect = { index ->
                    navController.navigate(tabs[index].destination) {
                        // One copy of each tab; switching keeps each tab's state.
                        popUpTo(navController.graph.findStartDestination().id) { saveState = true }
                        launchSingleTop = true
                        restoreState = true
                    }
                },
                // The side margins keep a bar that fills the width (large font) off the screen edges.
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .windowInsetsPadding(WindowInsets.navigationBars)
                    .padding(start = 16.dp, end = 16.dp, bottom = 22.dp),
            )
        }
    }
}

@Composable
private fun TabPlaceholder(text: StringResource) {
    Box(
        Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).padding(horizontal = 22.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = stringResource(text),
            style = MaterialTheme.typography.bodyLarge,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
    }
}
