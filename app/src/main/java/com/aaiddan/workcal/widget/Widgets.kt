package com.aaiddan.workcal.widget

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.glance.ColorFilter
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.ActionParameters
import androidx.glance.action.actionParametersOf
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.action.actionRunCallback
import androidx.glance.appwidget.state.updateAppWidgetState
import androidx.glance.currentState
import androidx.glance.layout.size
import com.aaiddan.workcal.R
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.LinearProgressIndicator
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.appwidget.updateAll
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.ColumnScope
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.aaiddan.workcal.MainActivity
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle as JTextStyle
import java.time.temporal.ChronoUnit
import java.util.Locale

// ---------------------------------------------------------------------------
// Refreshing: the app calls this whenever notes or settings change.
// ---------------------------------------------------------------------------
object WidgetUpdater {
    fun refresh(context: Context) {
        val app = context.applicationContext
        CoroutineScope(SupervisorJob() + Dispatchers.Default).launch {
            listOf(TodayWidget(), PaydayWidget(), HolidayWidget(), WeekWidget(), MonthWidget()).forEach {
                runCatching { it.updateAll(app) }
            }
        }
    }
}

// ---------------------------------------------------------------------------
// Shared pieces
// ---------------------------------------------------------------------------
@Composable
private fun T(
    text: String,
    size: TextUnit,
    color: Color,
    weight: FontWeight = FontWeight.Normal,
    align: TextAlign = TextAlign.Start,
    modifier: GlanceModifier = GlanceModifier,
) {
    Text(
        text = text,
        modifier = modifier,
        maxLines = 1,
        style = TextStyle(color = ColorProvider(color), fontSize = size, fontWeight = weight, textAlign = align),
    )
}

@Composable
private fun Card(d: WidgetData, content: @Composable ColumnScope.() -> Unit) {
    Column(
        modifier = GlanceModifier
            .fillMaxSize()
            .cornerRadius(28.dp)
            .background(d.bg)
            .padding(horizontal = 14.dp, vertical = 14.dp)
            .clickable(actionStartActivity<MainActivity>()),
        content = content,
    )
}

private val shortDate = DateTimeFormatter.ofPattern("EEE d MMM", Locale.UK)

private fun nextChange(d: WidgetData, from: LocalDate): LocalDate {
    val working = d.isWork(from)
    var day = from.plusDays(1)
    var i = 0
    while (d.isWork(day) == working && i < 30) { day = day.plusDays(1); i++ }
    return day
}

private fun whenText(today: LocalDate, day: LocalDate): String =
    if (day == today.plusDays(1)) "Tomorrow" else day.format(shortDate)

/** Colours for one day tile, shared by the week and month widgets. */
private data class Tile(val bg: Color, val text: Color, val bold: Boolean, val tag: String)

private fun tileFor(d: WidgetData, day: LocalDate): Tile {
    val work = d.isWork(day)
    val isToday = day == d.today
    return when {
        d.isHoliday(day) -> Tile(d.redTile, d.red, true, "Hol")
        d.isPayday(day) -> Tile(d.goldTile, d.gold, true, "Pay")
        d.isBankHoliday(day) -> Tile(d.tealTile, d.teal, true, "BH")
        isToday && work -> Tile(d.work, Color.White, true, "Today")
        isToday -> Tile(d.blue, Color.White, true, "Today")
        work -> Tile(d.workTile, d.workText, true, "")
        else -> Tile(d.tile, d.fg.copy(alpha = 0.8f), false, "")
    }
}

// ---------------------------------------------------------------------------
// 1. Today (2x2)
// ---------------------------------------------------------------------------
class TodayWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = WidgetData.load(context)
        provideContent { TodayContent(d) }
    }
}

class TodayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = TodayWidget()
}

@Composable
private fun TodayContent(d: WidgetData) {
    val today = d.today
    val work = d.isWork(today)
    val holiday = d.isHoliday(today)
    val change = nextChange(d, today)
    val daysAway = ChronoUnit.DAYS.between(today, change)

    val status = when {
        holiday -> "On holiday"
        work -> "Work day"
        else -> "Day off"
    }
    val pill = when {
        holiday -> "Enjoy it"
        work -> "Shift ${d.shiftNumber(today)} of 6"
        daysAway == 1L -> "Back in tomorrow"
        else -> "Back in $daysAway days"
    }
    val pillBg = when {
        holiday -> d.redTile
        work -> d.workTile
        else -> d.track
    }
    val pillFg = when {
        holiday -> d.red
        work -> d.workText
        else -> d.fg
    }

    Card(d) {
        T(today.format(shortDate).uppercase(Locale.UK), 12.sp, d.muted, FontWeight.Bold)
        Spacer(GlanceModifier.defaultWeight())
        T(status, 26.sp, d.fg, FontWeight.Bold)
        Spacer(GlanceModifier.height(6.dp))
        Box(GlanceModifier.cornerRadius(12.dp).background(pillBg).padding(horizontal = 9.dp, vertical = 3.dp)) {
            T(pill, 12.sp, pillFg, FontWeight.Bold)
        }
        Spacer(GlanceModifier.defaultWeight())
        T(if (work) "Next day off" else "Next shift", 11.sp, d.muted)
        T(whenText(today, change), 14.sp, d.fg, FontWeight.Bold)
    }
}

// ---------------------------------------------------------------------------
// 2. Payday (2x2)
// ---------------------------------------------------------------------------
class PaydayWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = WidgetData.load(context)
        provideContent { PaydayContent(d) }
    }
}

class PaydayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = PaydayWidget()
}

@Composable
private fun PaydayContent(d: WidgetData) {
    val today = d.today
    var pay = today.withDayOfMonth(18)
    if (pay.isBefore(today)) pay = today.plusMonths(1).withDayOfMonth(18)
    val n = ChronoUnit.DAYS.between(today, pay)

    Card(d) {
        T("PAYDAY", 12.sp, d.muted, FontWeight.Bold)
        Spacer(GlanceModifier.defaultWeight())
        if (n == 0L) {
            T("Today", 40.sp, d.gold, FontWeight.Bold)
        } else {
            Row(verticalAlignment = Alignment.Bottom) {
                T("$n", 52.sp, d.gold, FontWeight.Bold)
                T(if (n == 1L) " day" else " days", 16.sp, d.fg, FontWeight.Bold, modifier = GlanceModifier.padding(bottom = 8.dp))
            }
        }
        Spacer(GlanceModifier.defaultWeight())
        T(if (n == 0L) "It's payday" else "Until payday", 11.sp, d.muted)
        T(pay.format(shortDate), 14.sp, d.fg, FontWeight.Bold)
    }
}

// ---------------------------------------------------------------------------
// 3. Holidays left (2x2)
// ---------------------------------------------------------------------------
class HolidayWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = WidgetData.load(context)
        provideContent { HolidayContent(d) }
    }
}

class HolidayWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = HolidayWidget()
}

@Composable
private fun HolidayContent(d: WidgetData) {
    val used = d.holidaysUsed
    val left = d.allowance - used
    val barColor = when {
        left <= 3 -> Color(0xFFFF453A)
        left <= 7 -> Color(0xFFFFD60A)
        else -> Color(0xFF34C759)
    }
    Card(d) {
        T("HOLIDAYS", 12.sp, d.muted, FontWeight.Bold)
        Spacer(GlanceModifier.defaultWeight())
        Row(verticalAlignment = Alignment.Bottom) {
            T("$left", 44.sp, d.fg, FontWeight.Bold)
            T(" days left", 13.sp, d.muted, FontWeight.Bold, modifier = GlanceModifier.padding(bottom = 8.dp))
        }
        Spacer(GlanceModifier.height(8.dp))
        LinearProgressIndicator(
            progress = (left.toFloat() / d.allowance).coerceIn(0f, 1f),
            modifier = GlanceModifier.fillMaxWidth().height(8.dp).cornerRadius(4.dp),
            color = ColorProvider(barColor),
            backgroundColor = ColorProvider(d.track),
        )
        Spacer(GlanceModifier.defaultWeight())
        T("$used of ${d.allowance} booked", 12.sp, d.muted)
    }
}

// ---------------------------------------------------------------------------
// 4. Next 7 days (4x2)
// ---------------------------------------------------------------------------
class WeekWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = WidgetData.load(context)
        provideContent { WeekContent(d) }
    }
}

class WeekWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = WeekWidget()
}

@Composable
private fun WeekContent(d: WidgetData) {
    val days = (0L until 7L).map { d.today.plusDays(it) }
    val shifts = days.count { d.isWork(it) && !d.isHoliday(it) }
    Card(d) {
        Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            T("NEXT 7 DAYS", 12.sp, d.muted, FontWeight.Bold, modifier = GlanceModifier.defaultWeight())
            T(if (shifts == 1) "1 shift" else "$shifts shifts", 13.sp, d.workText, FontWeight.Bold)
        }
        Spacer(GlanceModifier.defaultWeight())
        Row(GlanceModifier.fillMaxWidth()) {
            days.forEach { day ->
                val tile = tileFor(d, day)
                Column(
                    GlanceModifier.defaultWeight().padding(horizontal = 2.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    T(
                        day.dayOfWeek.getDisplayName(JTextStyle.SHORT, Locale.UK),
                        11.sp, if (day == d.today) d.fg else d.muted, FontWeight.Bold,
                    )
                    Spacer(GlanceModifier.height(4.dp))
                    Box(
                        GlanceModifier.fillMaxWidth().height(40.dp).cornerRadius(12.dp).background(tile.bg),
                        contentAlignment = Alignment.Center,
                    ) {
                        T("${day.dayOfMonth}", 16.sp, tile.text, if (tile.bold) FontWeight.Bold else FontWeight.Medium)
                    }
                    Spacer(GlanceModifier.height(3.dp))
                    T(tile.tag, 10.sp, if (tile.tag == "Today") d.fg else tile.text, FontWeight.Bold)
                }
            }
        }
        Spacer(GlanceModifier.defaultWeight())
    }
}

// ---------------------------------------------------------------------------
// 5. Month (4x4)
// ---------------------------------------------------------------------------
class MonthWidget : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val d = WidgetData.load(context)
        provideContent {
            // How many months away from this month the widget is showing (saved per widget).
            val shown = currentState(MonthOffsetKey) ?: 0
            MonthContent(d, shown)
        }
    }
}

class MonthWidgetReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = MonthWidget()
}

private val MonthOffsetKey = intPreferencesKey("monthOffset")
private val DeltaKey = ActionParameters.Key<Int>("delta")

/** ‹ and › move by a month; tapping the month name (delta 0) goes back to this month. */
class ChangeMonthAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val delta = parameters[DeltaKey] ?: 0
        updateAppWidgetState(context, glanceId) { prefs ->
            val current = prefs[MonthOffsetKey] ?: 0
            prefs[MonthOffsetKey] = if (delta == 0) 0 else (current + delta).coerceIn(-24, 24)
        }
        MonthWidget().update(context, glanceId)
    }
}

@Composable
private fun ArrowButton(d: WidgetData, icon: Int, desc: String, delta: Int) {
    Box(
        GlanceModifier
            .size(36.dp)
            .cornerRadius(18.dp)
            .background(d.track)
            .clickable(actionRunCallback<ChangeMonthAction>(actionParametersOf(DeltaKey to delta))),
        contentAlignment = Alignment.Center,
    ) {
        Image(
            provider = ImageProvider(icon),
            contentDescription = desc,
            modifier = GlanceModifier.size(20.dp),
            colorFilter = ColorFilter.tint(ColorProvider(d.fg)),
        )
    }
}

@Composable
private fun MonthContent(d: WidgetData, shown: Int) {
    val thisMonth = YearMonth.from(d.today)
    val month = thisMonth.plusMonths(shown.toLong())
    val offset = month.atDay(1).dayOfWeek.value % 7 // Sunday first
    val len = month.lengthOfMonth()
    val rows = (offset + len + 6) / 7
    val isThisMonth = shown == 0
    val firstCounted = if (isThisMonth) d.today.dayOfMonth else 1
    val shifts = (firstCounted..len).count {
        val day = month.atDay(it)
        d.isWork(day) && !d.isHoliday(day)
    }
    val shiftText = when {
        isThisMonth && shifts == 1 -> "1 shift left"
        isThisMonth -> "$shifts shifts left"
        shifts == 1 -> "1 shift"
        else -> "$shifts shifts"
    }

    Card(d) {
        Row(GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            ArrowButton(d, R.drawable.ic_chevron_left, "Previous month", -1)
            Column(
                GlanceModifier
                    .defaultWeight()
                    .padding(horizontal = 8.dp)
                    .clickable(actionRunCallback<ChangeMonthAction>(actionParametersOf(DeltaKey to 0))),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                T(
                    month.month.getDisplayName(JTextStyle.FULL, Locale.UK) + " " + month.year,
                    17.sp, d.fg, FontWeight.Bold,
                )
                T(if (isThisMonth) shiftText else "$shiftText · tap for today", 11.sp, d.muted, FontWeight.Medium)
            }
            ArrowButton(d, R.drawable.ic_chevron_right, "Next month", 1)
        }
        Spacer(GlanceModifier.height(6.dp))
        Row(GlanceModifier.fillMaxWidth()) {
            listOf("S", "M", "T", "W", "T", "F", "S").forEachIndexed { i, s ->
                T(
                    s, 10.sp,
                    if (i == 0 || i == 6) (if (d.light) Color(0xFFB3261E) else Color(0xFFFF8A80)) else d.muted,
                    FontWeight.Bold, TextAlign.Center, GlanceModifier.defaultWeight(),
                )
            }
        }
        for (r in 0 until rows) {
            Row(GlanceModifier.fillMaxWidth().defaultWeight()) {
                for (c in 0 until 7) {
                    val n = r * 7 + c - offset + 1
                    Box(GlanceModifier.defaultWeight().fillMaxHeight().padding(2.dp)) {
                        if (n in 1..len) {
                            val tile = tileFor(d, month.atDay(n))
                            Box(
                                GlanceModifier.fillMaxSize().cornerRadius(10.dp).background(tile.bg),
                                contentAlignment = Alignment.Center,
                            ) {
                                T("$n", 13.sp, tile.text, if (tile.bold) FontWeight.Bold else FontWeight.Medium)
                            }
                        }
                    }
                }
            }
        }
    }
}
