package com.wenubey.dzialomat.core.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The floating Automacik tab bar: one text pill per entry of [labels], with the [selected] one filled
 * sun-yellow. The filled pill is a shape cue, so selection is never shown by colour alone. Each tab is
 * announced as a tab with its selected state, and switches without animation.
 *
 * Every tab is as wide as the widest one, and at least 96 x 52 dp. With a large font or display size the
 * bar can need more width than it gets. It then takes the width it gets and the tabs share it equally,
 * so 156 dp still leaves every tab 44 dp. A label stays on one line: it shrinks from its scaled size back
 * toward its default 14 dp and is ellipsized only if it does not fit even then. Each label shrinks on
 * its own, so a short label can stay larger than a long one.
 */
@Composable
fun PillTabBar(labels: List<String>, selected: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    // The default 14 dp in sp at the user's font scale. Above 14 sp (a scale under 1) TextAutoSize
    // lowers it to the maximum, so the label stays at 14 sp.
    val smallestLabel = with(LocalDensity.current) { 14.dp.toSp() }
    Row(
        modifier = modifier
            .width(IntrinsicSize.Max)
            .clip(CircleShape)
            .background(AutomacikColors.Deep)
            .padding(6.dp)
            .selectableGroup(),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        labels.forEachIndexed { index, label ->
            val isSelected = index == selected
            Box(
                modifier = Modifier
                    .weight(1f)
                    .defaultMinSize(minWidth = 96.dp, minHeight = 52.dp)
                    .clip(CircleShape)
                    .background(if (isSelected) AutomacikColors.Sun else Color.Transparent)
                    .selectable(selected = isSelected, role = Role.Tab, onClick = { onSelect(index) }),
                contentAlignment = Alignment.Center,
            ) {
                // fontSize is the size the bar measures its natural width at; autoSize picks the drawn size.
                Text(
                    text = label,
                    color = if (isSelected) AutomacikColors.Night else AutomacikColors.Muted,
                    autoSize = TextAutoSize.StepBased(minFontSize = smallestLabel, maxFontSize = 14.sp),
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    overflow = TextOverflow.Ellipsis,
                    maxLines = 1,
                    modifier = Modifier.padding(horizontal = 6.dp),
                )
            }
        }
    }
}
