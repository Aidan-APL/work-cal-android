package com.aaiddan.workcal

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Check
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import kotlin.math.roundToInt

// MARK: - Note sheet
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NoteSheet(date: LocalDate, state: AppState, c: AppColors, onDismiss: () -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    var text by remember(date) { mutableStateOf(state.note(date)) }
    val existing = state.note(date).isNotEmpty()

    fun close() {
        scope.launch { sheetState.hide() }.invokeOnCompletion { onDismiss() }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = c.bgCard,
    ) {
        Column(
            Modifier.fillMaxWidth().padding(start = 20.dp, end = 20.dp, bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(date.format(DateTimeFormatter.ofPattern("MMMM yyyy")), fontSize = 12.sp, color = c.textSecondary)
                Text(
                    date.format(DateTimeFormatter.ofPattern("EEEE d")),
                    fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.textPrimary,
                )
            }

            // Holiday quick button
            val holidayShape = RoundedCornerShape(10.dp)
            Row(
                Modifier
                    .clip(holidayShape)
                    .background(Palette.red.copy(alpha = 0.12f))
                    .border(1.dp, Palette.red.copy(alpha = 0.3f), holidayShape)
                    .clickable { text = HOLIDAY_PREFIX }
                    .padding(horizontal = 14.dp, vertical = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text("🏖️", fontSize = 14.sp)
                Text("Holiday", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Palette.red)
            }

            // Note input
            val interaction = remember { MutableInteractionSource() }
            val focused by interaction.collectIsFocusedAsState()
            val fieldShape = RoundedCornerShape(14.dp)
            BasicTextField(
                value = text,
                onValueChange = { text = it },
                interactionSource = interaction,
                textStyle = TextStyle(fontSize = 16.sp, color = c.textPrimary),
                cursorBrush = SolidColor(Palette.blue),
                minLines = 5,
                maxLines = 10,
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(fieldShape)
                    .background(c.buttonBg)
                    .border(1.dp, if (focused) Palette.blue.copy(alpha = 0.5f) else c.border, fieldShape)
                    .padding(14.dp),
                decorationBox = { inner ->
                    Box {
                        if (text.isEmpty()) {
                            Text("Add a note for this day…", fontSize = 16.sp, color = c.textMuted)
                        }
                        inner()
                    }
                },
            )

            // Action buttons
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                if (existing) {
                    SheetButton(
                        "Delete", Palette.red, SolidColor(Palette.red.copy(alpha = 0.15f)),
                        Palette.red.copy(alpha = 0.3f), Modifier.weight(1f),
                    ) {
                        state.saveNote(date, "")
                        close()
                    }
                }
                SheetButton(
                    "Cancel", c.textPrimary.copy(alpha = 0.7f), SolidColor(c.buttonBg),
                    c.border, Modifier.weight(1f),
                ) { close() }
                SheetButton(
                    "Save", Color.White, Brush.horizontalGradient(listOf(Palette.blue, Palette.indigo)),
                    Color.Transparent, Modifier.weight(1f), bold = true,
                ) {
                    state.saveNote(date, text)
                    close()
                }
            }
        }
    }
}

@Composable
private fun SheetButton(
    label: String,
    fg: Color,
    bg: Brush,
    borderColor: Color,
    modifier: Modifier,
    bold: Boolean = false,
    onClick: () -> Unit,
) {
    val shape = RoundedCornerShape(14.dp)
    Box(
        modifier
            .height(50.dp)
            .clip(shape)
            .background(bg)
            .border(1.dp, borderColor, shape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(label, color = fg, fontSize = 15.sp, fontWeight = if (bold) FontWeight.Bold else FontWeight.SemiBold)
    }
}

// MARK: - Settings sheet
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsSheet(state: AppState, c: AppColors, onDismiss: () -> Unit) {
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
    val scope = rememberCoroutineScope()
    val sliderColors = SliderDefaults.colors(
        thumbColor = Palette.blue,
        activeTrackColor = Palette.blue,
        inactiveTrackColor = c.border,
        activeTickColor = Color.Transparent,
        inactiveTickColor = Color.Transparent,
    )

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = c.bgCard,
    ) {
        Column(
            Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(start = 20.dp, end = 20.dp, bottom = 20.dp),
            verticalArrangement = Arrangement.spacedBy(24.dp),
        ) {
            Text("Settings", fontSize = 28.sp, fontWeight = FontWeight.Bold, color = c.textPrimary)

            // Light / Dark toggle
            SettingsSection("APPEARANCE", c) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        if (state.isLightMode) "☀️" else "🌙",
                        fontSize = 16.sp,
                    )
                    Spacer(Modifier.size(8.dp))
                    Text(
                        if (state.isLightMode) "Light Mode" else "Dark Mode",
                        fontSize = 15.sp, fontWeight = FontWeight.Medium, color = c.textPrimary,
                        modifier = Modifier.weight(1f),
                    )
                    Switch(
                        checked = state.isLightMode,
                        onCheckedChange = { state.isLightMode = it },
                        colors = SwitchDefaults.colors(
                            checkedTrackColor = Palette.blue,
                            checkedThumbColor = Color.White,
                            checkedBorderColor = Palette.blue,
                        ),
                    )
                }
            }

            // Font size
            SettingsSection("CALENDAR NUMBER SIZE", c) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("A", fontSize = 12.sp, color = c.textSecondary)
                    Slider(
                        value = state.fontSize.toFloat(),
                        onValueChange = { state.fontSize = it.roundToInt().toDouble() },
                        valueRange = 12f..22f,
                        steps = 9,
                        colors = sliderColors,
                        modifier = Modifier.weight(1f).padding(horizontal = 8.dp),
                    )
                    Text("A", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = c.textSecondary)
                }
                Text(
                    "Preview: ${state.fontSize.roundToInt()}pt",
                    fontSize = state.fontSize.sp, fontWeight = FontWeight.SemiBold, color = c.work,
                    modifier = Modifier.align(Alignment.CenterHorizontally),
                )
            }

            // Cell size
            SettingsSection("DAY CELL SIZE", c) {
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(
                        Triple("14", false, false),
                        Triple("15", true, false),
                        Triple("16", false, false),
                        Triple("17", false, true),
                        Triple("18", false, false),
                    ).forEach { (day, isWork, isToday) ->
                        val shape = RoundedCornerShape(8.dp)
                        Box(
                            Modifier
                                .weight(1f)
                                .height((44.0 * state.cellSize).dp)
                                .clip(shape)
                                .background(if (isWork) c.work.copy(alpha = 0.18f) else if (isToday) Palette.blue else c.bgCell)
                                .border(
                                    1.5.dp,
                                    if (isWork) c.work.copy(alpha = 0.4f) else if (isToday) Palette.blue else c.border,
                                    shape,
                                ),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                day,
                                fontSize = state.fontSize.sp,
                                fontWeight = if (isWork || isToday) FontWeight.Bold else FontWeight.Normal,
                                color = if (isWork) c.work else if (isToday) Color.White else c.textPrimary,
                            )
                        }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(Modifier.size(12.dp).border(1.5.dp, c.textSecondary, RoundedCornerShape(2.dp)))
                    Slider(
                        value = state.cellSize.toFloat(),
                        onValueChange = { state.cellSize = (it * 10).roundToInt() / 10.0 },
                        valueRange = 0.7f..1.4f,
                        steps = 6,
                        colors = sliderColors,
                        modifier = Modifier.weight(1f).padding(horizontal = 8.dp),
                    )
                    Box(Modifier.size(20.dp).clip(RoundedCornerShape(3.dp)).background(c.textSecondary))
                }
                Text(
                    when {
                        state.cellSize == 1.0 -> "Default size"
                        state.cellSize < 1.0 -> "Compact"
                        else -> "Large"
                    },
                    fontSize = 13.sp, color = c.textSecondary,
                    modifier = Modifier.align(Alignment.CenterHorizontally),
                )
            }

            // Work day colour picker
            SettingsSection("WORK DAY COLOUR", c) {
                workColorOptions.chunked(4).forEach { row ->
                    Row(Modifier.fillMaxWidth()) {
                        row.forEach { (name, hexValue) ->
                            Column(
                                Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .clickable { state.workColorHex = hexValue }
                                    .padding(vertical = 4.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Box(
                                    Modifier.size(44.dp).clip(CircleShape).background(hex(hexValue)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    if (state.workColorHex.equals(hexValue, ignoreCase = true)) {
                                        Icon(Icons.Filled.Check, contentDescription = "Selected", tint = Color.White)
                                    }
                                }
                                Text(name, fontSize = 11.sp, color = c.textSecondary)
                            }
                        }
                    }
                }
            }

            SheetButton(
                "Done", Color.White, Brush.horizontalGradient(listOf(Palette.blue, Palette.indigo)),
                Color.Transparent, Modifier.fillMaxWidth(), bold = true,
            ) {
                scope.launch { sheetState.hide() }.invokeOnCompletion { onDismiss() }
            }
        }
    }
}

@Composable
private fun SettingsSection(title: String, c: AppColors, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(title, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.8.sp, color = c.textMuted)
        val shape = RoundedCornerShape(14.dp)
        Column(
            Modifier
                .fillMaxWidth()
                .clip(shape)
                .background(c.buttonBg)
                .border(1.dp, c.border, shape)
                .heightIn(min = 0.dp)
                .padding(14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
            content = content,
        )
    }
}
