package com.aaiddan.workcal

import android.view.HapticFeedbackConstants
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.util.Locale
import kotlin.math.ceil
import kotlin.math.max
import kotlin.math.min

@Composable
fun CalendarScreen(state: AppState) {
    val c = remember(state.isLightMode, state.workColorHex) {
        AppColors(state.isLightMode, state.workColorHex)
    }
    val view = LocalView.current
    val scope = rememberCoroutineScope()

    var displayMonth by rememberSaveable { mutableStateOf(YearMonth.now()) }
    var slideDir by remember { mutableIntStateOf(1) }
    var selectedDate by rememberSaveable { mutableStateOf<LocalDate?>(null) }
    var showSettings by rememberSaveable { mutableStateOf(false) }
    var showAllowanceEditor by rememberSaveable { mutableStateOf(false) }
    val dragOffset = remember { Animatable(0f) }

    fun goTo(month: YearMonth) {
        if (month == displayMonth) return
        slideDir = if (month > displayMonth) 1 else -1
        displayMonth = month
    }

    fun changeMonth(next: Boolean) {
        view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        goTo(displayMonth.plusMonths(if (next) 1 else -1))
    }

    Box(
        Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(c.bgPrimary, c.bgSecondary)))
    ) {
        Column(
            Modifier
                .fillMaxSize()
                .windowInsetsPadding(
                    WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal + WindowInsetsSides.Bottom)
                )
        ) {
            Header(
                c = c,
                month = displayMonth,
                swapped = state.swapped,
                onPrev = { changeMonth(false) },
                onNext = { changeMonth(true) },
                onSettings = { showSettings = true },
                onToday = { goTo(YearMonth.now()) },
                onSwap = {
                    view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    state.swapped = !state.swapped
                },
            )
            DayLabels(c)

            // ---- Calendar grid with swipe between months ----
            val thresholdPx = with(LocalDensity.current) { 50.dp.toPx() }
            Box(
                Modifier
                    .fillMaxWidth()
                    .clipToBounds()
                    .pointerInput(Unit) {
                        var total = 0f
                        detectHorizontalDragGestures(
                            onDragStart = { total = 0f },
                            onDragEnd = {
                                when {
                                    total < -thresholdPx -> changeMonth(true)
                                    total > thresholdPx -> changeMonth(false)
                                }
                                scope.launch {
                                    dragOffset.animateTo(0f, spring(dampingRatio = 0.8f, stiffness = 400f))
                                }
                            },
                            onDragCancel = { scope.launch { dragOffset.animateTo(0f) } },
                        ) { change, amount ->
                            change.consume()
                            total += amount
                            scope.launch { dragOffset.snapTo(total * 0.4f) }
                        }
                    }
                    .graphicsLayer { translationX = dragOffset.value }
            ) {
                AnimatedContent(
                    targetState = displayMonth,
                    transitionSpec = {
                        val d = slideDir
                        (slideInHorizontally(tween(250)) { it * d } + fadeIn(tween(250)))
                            .togetherWith(slideOutHorizontally(tween(200)) { -it * d } + fadeOut(tween(200)))
                            .using(SizeTransform(clip = false))
                    },
                    label = "month",
                ) { month ->
                    CalendarGrid(state, c, month) { selectedDate = it }
                }
            }

            Legend(c)
            HolidayCounter(state, c) { showAllowanceEditor = true }
            NotesList(state, c, displayMonth, Modifier.weight(1f)) { selectedDate = it }
        }
    }

    selectedDate?.let { date ->
        NoteSheet(date = date, state = state, c = c, onDismiss = { selectedDate = null })
    }
    if (showSettings) {
        SettingsSheet(state = state, c = c, onDismiss = { showSettings = false })
    }
    if (showAllowanceEditor) {
        AllowanceDialog(
            current = state.holidayAllowance,
            onSave = { state.holidayAllowance = it; showAllowanceEditor = false },
            onDismiss = { showAllowanceEditor = false },
        )
    }
}

// MARK: Header
@Composable
private fun Header(
    c: AppColors,
    month: YearMonth,
    swapped: Boolean,
    onPrev: () -> Unit,
    onNext: () -> Unit,
    onSettings: () -> Unit,
    onToday: () -> Unit,
    onSwap: () -> Unit,
) {
    Column(
        Modifier
            .fillMaxWidth()
            .background(c.bgHeader)
            .statusBarsPadding()
            .padding(start = 20.dp, end = 20.dp, top = 20.dp, bottom = 12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    month.year.toString(),
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold,
                    color = c.textSecondary, letterSpacing = 0.5.sp,
                )
                Text(
                    month.month.getDisplayName(TextStyle.FULL, Locale.getDefault()),
                    fontSize = 34.sp, fontWeight = FontWeight.Bold, color = c.textPrimary,
                )
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                CircleIconButton(Icons.AutoMirrored.Filled.KeyboardArrowLeft, "Previous month", c.textPrimary, c, onPrev)
                CircleIconButton(Icons.AutoMirrored.Filled.KeyboardArrowRight, "Next month", c.textPrimary, c, onNext)
                CircleIconButton(Icons.Filled.Settings, "Settings", c.textSecondary, c, onSettings)
            }
        }

        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            PillButton(
                text = "Today",
                fg = c.textSecondary, bg = c.buttonBg, borderColor = c.border,
                modifier = Modifier.weight(1f), onClick = onToday,
            )
            PillButton(
                text = "⇄  Swap Rota",
                fg = if (swapped) c.work else c.textSecondary,
                bg = if (swapped) c.work.copy(alpha = 0.15f) else c.buttonBg,
                borderColor = if (swapped) c.work.copy(alpha = 0.4f) else c.border,
                modifier = Modifier.weight(1f), onClick = onSwap,
            )
        }
    }
    Box(Modifier.fillMaxWidth().height(1.dp).background(c.border))
}

@Composable
private fun CircleIconButton(icon: ImageVector, desc: String, tint: Color, c: AppColors, onClick: () -> Unit) {
    Box(
        Modifier
            .size(36.dp)
            .clip(CircleShape)
            .background(c.buttonBg)
            .border(1.dp, c.border, CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, contentDescription = desc, tint = tint, modifier = Modifier.size(22.dp))
    }
}

@Composable
private fun PillButton(text: String, fg: Color, bg: Color, borderColor: Color, modifier: Modifier, onClick: () -> Unit) {
    val shape = RoundedCornerShape(12.dp)
    Box(
        modifier
            .height(36.dp)
            .clip(shape)
            .background(bg)
            .border(1.dp, borderColor, shape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(text, color = fg, fontSize = 13.sp, fontWeight = FontWeight.SemiBold, maxLines = 1)
    }
}

// MARK: Day labels
@Composable
private fun DayLabels(c: AppColors) {
    Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 4.dp)) {
        listOf("Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat").forEach { d ->
            Text(
                d.uppercase(),
                modifier = Modifier.weight(1f),
                textAlign = TextAlign.Center,
                fontSize = 11.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.8.sp,
                color = if (d == "Sun" || d == "Sat") Color.Red.copy(alpha = 0.5f) else c.textMuted,
            )
        }
    }
}

// MARK: Calendar grid
@Composable
private fun CalendarGrid(state: AppState, c: AppColors, month: YearMonth, onTap: (LocalDate) -> Unit) {
    val today = LocalDate.now()
    val first = month.atDay(1)
    val offset = first.dayOfWeek.value % 7 // Sunday = 0
    val daysInMonth = month.lengthOfMonth()
    val totalCells = ceil((offset + daysInMonth) / 7.0).toInt() * 7

    val cellHeight = (44.0 * state.cellSize).dp
    val spacing = max(1.0, 3.0 * state.cellSize).dp
    val hPad = max(4.0, 16.0 * state.cellSize).dp

    Column(
        Modifier.fillMaxWidth().padding(start = hPad, end = hPad, bottom = 8.dp),
        verticalArrangement = Arrangement.spacedBy(spacing),
    ) {
        for (row in 0 until totalCells / 7) {
            Row(horizontalArrangement = Arrangement.spacedBy(spacing)) {
                for (col in 0 until 7) {
                    val day = row * 7 + col - offset + 1
                    Box(Modifier.weight(1f).height(cellHeight)) {
                        if (day in 1..daysInMonth) {
                            val date = month.atDay(day)
                            val isWork = WorkRotation.isWorkDay(date, state.swapped)
                            DayCell(
                                day = day,
                                isToday = date == today,
                                isWork = isWork,
                                isPayday = day == 18,
                                isBankHoliday = isWork && UKBankHolidays.isBankHoliday(date),
                                isHoliday = state.isHoliday(date),
                                hasNote = state.hasNote(date),
                                c = c,
                                fontSize = state.fontSize,
                                onTap = { onTap(date) },
                            )
                        }
                    }
                }
            }
        }
    }
}

// MARK: Day cell
@Composable
private fun DayCell(
    day: Int,
    isToday: Boolean,
    isWork: Boolean,
    isPayday: Boolean,
    isBankHoliday: Boolean,
    isHoliday: Boolean,
    hasNote: Boolean,
    c: AppColors,
    fontSize: Double,
    onTap: () -> Unit,
) {
    val view = LocalView.current
    val shape = RoundedCornerShape(10.dp)

    val background = when {
        isHoliday -> Palette.red.copy(alpha = 0.2f)
        isPayday && isWork -> Palette.yellow.copy(alpha = 0.2f)
        isPayday -> Palette.yellow.copy(alpha = 0.15f)
        isBankHoliday -> Palette.teal.copy(alpha = 0.15f)
        isWork -> c.work.copy(alpha = if (isToday) 0.3f else 0.18f)
        isToday -> Palette.blue
        hasNote -> if (c.isLight) Color.Black.copy(alpha = 0.06f) else Color.White.copy(alpha = 0.1f)
        else -> if (c.isLight) Color.Black.copy(alpha = 0.04f) else Color.White.copy(alpha = 0.04f)
    }
    val borderColor = when {
        isHoliday -> Palette.red.copy(alpha = 0.5f)
        isPayday -> Palette.yellow.copy(alpha = 0.5f)
        isBankHoliday -> Palette.teal.copy(alpha = 0.4f)
        isToday && isWork -> c.work
        isToday -> Palette.blue
        isWork -> c.work.copy(alpha = 0.4f)
        else -> Color.Transparent
    }
    val textColor = when {
        isHoliday -> Palette.red
        isPayday -> Palette.yellow
        isBankHoliday -> Palette.teal
        isWork -> if (isToday) Color.White else c.work
        isToday -> Color.White
        else -> if (c.isLight) Color.Black.copy(alpha = 0.75f) else Color.White.copy(alpha = 0.85f)
    }

    Box(Modifier.fillMaxSize()) {
        // Today pulse ring
        if (isToday) {
            val pulse = rememberInfiniteTransition(label = "pulse")
            val p by pulse.animateFloat(
                initialValue = 0f, targetValue = 1f,
                animationSpec = infiniteRepeatable(tween(1500, easing = LinearOutSlowInEasing), RepeatMode.Restart),
                label = "p",
            )
            Box(
                Modifier
                    .matchParentSize()
                    .graphicsLayer { scaleX = 1f + 0.25f * p; scaleY = 1f + 0.25f * p }
                    .border((1f + 5f * p).dp, Palette.blue.copy(alpha = 0.5f * (1f - p)), shape)
            )
        }

        Column(
            Modifier
                .matchParentSize()
                .clip(shape)
                .background(background)
                .border(if (isToday) 2.dp else 1.dp, borderColor, shape)
                .clickable {
                    view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    onTap()
                },
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp, Alignment.CenterVertically),
        ) {
            Text(
                "$day",
                fontSize = fontSize.sp,
                fontWeight = if (isToday || isWork) FontWeight.Bold else FontWeight.Normal,
                color = textColor,
                lineHeight = fontSize.sp,
            )
            if (isBankHoliday) {
                Text(
                    "BH",
                    fontSize = 7.sp, lineHeight = 8.sp, fontWeight = FontWeight.Bold,
                    color = Palette.teal,
                    modifier = Modifier
                        .clip(RoundedCornerShape(3.dp))
                        .background(Palette.teal.copy(alpha = 0.2f))
                        .padding(horizontal = 3.dp),
                )
            }
            if (hasNote) {
                val dot = when {
                    isPayday -> Palette.yellow.copy(alpha = 0.8f)
                    isWork -> c.work.copy(alpha = 0.8f)
                    else -> Palette.blue
                }
                Box(Modifier.size(4.dp).clip(CircleShape).background(dot))
            }
        }
    }
}

// MARK: Legend
@Composable
private fun Legend(c: AppColors) {
    Row(
        Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .padding(horizontal = 20.dp)
            .padding(bottom = 8.dp),
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        LegendItem(c.work, "Work", c.textMuted)
        LegendItem(c.bgCell, "Day off", c.textMuted)
        LegendItem(Palette.yellow, "Payday", c.textMuted)
        LegendItem(Palette.teal, "Bank Holiday", c.textMuted)
        LegendItem(Palette.red, "Holiday", c.textMuted)
    }
}

@Composable
private fun LegendItem(color: Color, label: String, textColor: Color) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Box(Modifier.size(12.dp).clip(RoundedCornerShape(3.dp)).background(color))
        Text(label, fontSize = 11.sp, color = textColor)
    }
}

// MARK: Holiday counter
@Composable
private fun HolidayCounter(state: AppState, c: AppColors, onEdit: () -> Unit) {
    val used = state.holidaysUsed
    val allowance = state.holidayAllowance
    val remaining = allowance - used
    val progress by animateFloatAsState(
        targetValue = min(used.toFloat() / max(allowance, 1).toFloat(), 1f),
        animationSpec = tween(300), label = "progress",
    )
    val barColor = when {
        remaining <= 3 -> Palette.red
        remaining <= 7 -> Palette.yellow
        else -> Palette.green
    }

    Row(
        Modifier
            .fillMaxWidth()
            .background(c.bgHeader)
            .padding(horizontal = 20.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text("🏖️", fontSize = 20.sp)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    "Holiday Allowance",
                    fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = c.textPrimary,
                    modifier = Modifier.weight(1f),
                )
                Text("$used / $allowance used", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = c.textSecondary)
            }
            Box(
                Modifier
                    .fillMaxWidth()
                    .height(6.dp)
                    .clip(RoundedCornerShape(4.dp))
                    .background(c.buttonBg)
            ) {
                Box(
                    Modifier
                        .fillMaxHeight()
                        .fillMaxWidth(progress)
                        .clip(RoundedCornerShape(4.dp))
                        .background(barColor)
                )
            }
        }

        // Remaining badge — tappable
        val badgeShape = RoundedCornerShape(10.dp)
        Column(
            Modifier
                .width(44.dp)
                .clip(badgeShape)
                .background(c.buttonBg)
                .border(1.dp, c.border, badgeShape)
                .clickable(onClick = onEdit)
                .padding(vertical = 6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Text(
                "$remaining",
                fontSize = 18.sp, fontWeight = FontWeight.Bold, lineHeight = 20.sp,
                color = if (remaining <= 3) Palette.red else c.textPrimary,
            )
            Text("left", fontSize = 10.sp, lineHeight = 12.sp, color = c.textSecondary)
        }
    }
    Box(Modifier.fillMaxWidth().height(1.dp).background(c.border))
}

@Composable
private fun AllowanceDialog(current: Int, onSave: (Int) -> Unit, onDismiss: () -> Unit) {
    var input by remember { mutableStateOf(current.toString()) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Set Holiday Allowance") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text("Enter your total holiday allowance in days")
                OutlinedTextField(
                    value = input,
                    onValueChange = { v -> input = v.filter { it.isDigit() }.take(3) },
                    singleLine = true,
                    placeholder = { Text("Number of days") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                )
            }
        },
        confirmButton = {
            TextButton(onClick = {
                val v = input.toIntOrNull()
                if (v != null && v > 0) onSave(v) else onDismiss()
            }) { Text("Save") }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Cancel") } },
    )
}

// MARK: Notes list
@Composable
private fun NotesList(
    state: AppState,
    c: AppColors,
    month: YearMonth,
    modifier: Modifier,
    onTap: (LocalDate) -> Unit,
) {
    val prefix = "%04d-%02d-".format(month.year, month.monthValue)
    val monthNotes = state.notes.entries
        .filter { it.key.startsWith(prefix) }
        .mapNotNull { e -> runCatching { LocalDate.parse(e.key) }.getOrNull()?.let { it to e.value } }
        .sortedBy { it.first }

    Column(modifier.fillMaxWidth().padding(top = 12.dp)) {
        Text(
            "NOTES THIS MONTH",
            fontSize = 11.sp, fontWeight = FontWeight.SemiBold, letterSpacing = 0.8.sp,
            color = c.textMuted, textAlign = TextAlign.Center,
            modifier = Modifier.fillMaxWidth().padding(bottom = 8.dp),
        )
        if (monthNotes.isEmpty()) {
            Text(
                "Tap any day to add a note",
                fontSize = 14.sp, color = c.textMuted, textAlign = TextAlign.Center,
                modifier = Modifier.fillMaxWidth().padding(vertical = 20.dp),
            )
        } else {
            Column(
                Modifier
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, end = 16.dp, bottom = 16.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                monthNotes.forEach { (date, text) ->
                    NoteRow(date, text, c) { onTap(date) }
                }
            }
        }
    }
}

@Composable
private fun NoteRow(date: LocalDate, text: String, c: AppColors, onTap: () -> Unit) {
    val shape = RoundedCornerShape(14.dp)
    Column(
        Modifier
            .fillMaxWidth()
            .clip(shape)
            .background(c.textPrimary.copy(alpha = 0.05f))
            .border(1.dp, c.textPrimary.copy(alpha = 0.08f), shape)
            .clickable(onClick = onTap)
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                Modifier
                    .size(28.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(Brush.linearGradient(listOf(Palette.blue, Palette.indigo))),
                contentAlignment = Alignment.Center,
            ) {
                Text("${date.dayOfMonth}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color.White)
            }
            Text(date.format(DateTimeFormatter.ofPattern("EEEE")), fontSize = 12.sp, color = Color.Gray)
        }
        Text(text, fontSize = 14.sp, color = c.textPrimary, maxLines = 2, overflow = TextOverflow.Ellipsis)
    }
}
