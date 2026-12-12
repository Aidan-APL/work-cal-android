package com.aaiddan.workcal

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.aaiddan.workcal.widget.WidgetUpdater
import org.json.JSONObject
import java.time.LocalDate

const val HOLIDAY_PREFIX = "🏖️ Holiday"

/**
 * Holds everything the app saves: notes, settings, swap state and holiday allowance.
 * Every change is written straight to SharedPreferences.
 */
class AppState(context: Context) {
    private val appContext: Context = context.applicationContext
    private val prefs: SharedPreferences =
        appContext.getSharedPreferences("workcal", Context.MODE_PRIVATE)

    /** Redraw home-screen widgets after anything they show has changed. */
    private fun widgetsChanged() = WidgetUpdater.refresh(appContext)

    // ---- Notes (key = "yyyy-MM-dd") ----
    val notes = mutableStateMapOf<String, String>()

    init {
        prefs.getString(KEY_NOTES, null)?.let { raw ->
            runCatching {
                val json = JSONObject(raw)
                json.keys().forEach { k -> notes[k] = json.getString(k) }
            }
        }
    }

    fun note(date: LocalDate): String = notes[date.toString()] ?: ""
    fun hasNote(date: LocalDate): Boolean = note(date).isNotEmpty()
    fun isHoliday(date: LocalDate): Boolean = note(date).startsWith(HOLIDAY_PREFIX)

    fun saveNote(date: LocalDate, text: String) {
        val k = date.toString()
        if (text.isBlank()) notes.remove(k) else notes[k] = text
        val json = JSONObject()
        notes.forEach { (key, value) -> json.put(key, value) }
        prefs.edit().putString(KEY_NOTES, json.toString()).apply()
        widgetsChanged()
    }

    val holidaysUsed: Int get() = notes.values.count { it.startsWith(HOLIDAY_PREFIX) }

    // ---- Settings ----
    private var _isLightMode by mutableStateOf(prefs.getBoolean("isLightMode", false))
    var isLightMode: Boolean
        get() = _isLightMode
        set(v) { _isLightMode = v; prefs.edit().putBoolean("isLightMode", v).apply(); widgetsChanged() }

    private var _workColorHex by mutableStateOf(prefs.getString("workColorHex", "34c759") ?: "34c759")
    var workColorHex: String
        get() = _workColorHex
        set(v) { _workColorHex = v; prefs.edit().putString("workColorHex", v).apply(); widgetsChanged() }

    private var _fontSize by mutableDoubleStateOf(prefs.getFloat("fontSize", 15f).toDouble())
    var fontSize: Double
        get() = _fontSize
        set(v) { _fontSize = v; prefs.edit().putFloat("fontSize", v.toFloat()).apply() }

    private var _cellSize by mutableDoubleStateOf(prefs.getFloat("cellSize", 1f).toDouble())
    var cellSize: Double
        get() = _cellSize
        set(v) { _cellSize = v; prefs.edit().putFloat("cellSize", v.toFloat()).apply() }

    private var _swapped by mutableStateOf(prefs.getBoolean("swapped", false))
    var swapped: Boolean
        get() = _swapped
        set(v) { _swapped = v; prefs.edit().putBoolean("swapped", v).apply(); widgetsChanged() }

    private var _holidayAllowance by mutableIntStateOf(prefs.getInt("holidayAllowance", 18))
    var holidayAllowance: Int
        get() = _holidayAllowance
        set(v) { _holidayAllowance = v; prefs.edit().putInt("holidayAllowance", v).apply(); widgetsChanged() }

    companion object {
        private const val KEY_NOTES = "calendarNotes"
    }
}
