package com.aaiddan.workcal.widget

import android.content.Context
import androidx.compose.ui.graphics.Color
import com.aaiddan.workcal.HOLIDAY_PREFIX
import com.aaiddan.workcal.UKBankHolidays
import com.aaiddan.workcal.WorkRotation
import com.aaiddan.workcal.hex
import org.json.JSONObject
import java.time.DayOfWeek
import java.time.LocalDate

/** A snapshot of the app's saved data, read fresh each time a widget is drawn. */
class WidgetData(
    val today: LocalDate,
    private val notes: Map<String, String>,
    private val swapped: Boolean,
    val light: Boolean,
    val work: Color,
    val allowance: Int,
) {
    fun isWork(d: LocalDate) = WorkRotation.isWorkDay(d, swapped)
    fun isHoliday(d: LocalDate) = notes[d.toString()]?.startsWith(HOLIDAY_PREFIX) == true
    fun isBankHoliday(d: LocalDate) = isWork(d) && UKBankHolidays.isBankHoliday(d)
    fun isPayday(d: LocalDate) = d.dayOfMonth == 18

    /** Which shift of the 6 in this run [day] is, counting back over the Saturday gap. */
    fun shiftNumber(day: LocalDate): Int {
        var n = 1
        var prev = day.minusDays(1)
        repeat(7) {
            when {
                isWork(prev) -> n++
                prev.dayOfWeek == DayOfWeek.SATURDAY && isWork(prev.minusDays(1)) -> Unit
                else -> return n.coerceAtMost(6)
            }
            prev = prev.minusDays(1)
        }
        return n.coerceAtMost(6)
    }

    val holidaysUsed: Int = notes.values.count { it.startsWith(HOLIDAY_PREFIX) }

    // Colours, matching the app and the widget designs
    val bg: Color = if (light) Color.White else hex("1d2036")
    val fg: Color = if (light) hex("12131a") else Color.White
    val muted: Color = if (light) hex("5c6070") else hex("a3a8bd")
    val tile: Color = if (light) Color(0x0D12131A) else Color(0x0FFFFFFF)
    val track: Color = if (light) Color(0x1412131A) else Color(0x1AFFFFFF)
    val workTile: Color = work.copy(alpha = 0.18f)
    val workText: Color = if (light) work.darker() else work
    val gold: Color = if (light) hex("8a6400") else hex("ffd60a")
    val goldTile: Color = hex("ffd60a").copy(alpha = 0.18f)
    val teal: Color = if (light) hex("0b5d80") else hex("5ac8fa")
    val tealTile: Color = hex("5ac8fa").copy(alpha = 0.18f)
    val red: Color = if (light) hex("a1150c") else hex("ff6961")
    val redTile: Color = hex("ff453a").copy(alpha = 0.2f)
    val blue: Color = hex("0a84ff")

    companion object {
        fun load(context: Context): WidgetData {
            val prefs = context.getSharedPreferences("workcal", Context.MODE_PRIVATE)
            val notes = mutableMapOf<String, String>()
            prefs.getString("calendarNotes", null)?.let { raw ->
                runCatching {
                    val json = JSONObject(raw)
                    json.keys().forEach { k -> notes[k] = json.getString(k) }
                }
            }
            return WidgetData(
                today = LocalDate.now(),
                notes = notes,
                swapped = prefs.getBoolean("swapped", false),
                light = prefs.getBoolean("isLightMode", false),
                work = hex(prefs.getString("workColorHex", "34c759") ?: "34c759"),
                allowance = prefs.getInt("holidayAllowance", 18).coerceAtLeast(1),
            )
        }
    }
}

private fun Color.darker(f: Float = 0.5f) = Color(red * f, green * f, blue * f, alpha)
