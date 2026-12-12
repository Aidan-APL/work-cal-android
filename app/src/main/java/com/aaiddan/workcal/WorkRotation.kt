package com.aaiddan.workcal

import java.time.DayOfWeek
import java.time.LocalDate
import java.time.temporal.ChronoUnit

// Pattern: Wed, Thu, Fri, [Sat OFF], Sun, Mon, Tue -> 7 days off -> repeat
// Anchor: Wednesday 4th March 2026 = day 0 of cycle
object WorkRotation {
    private val anchorDate: LocalDate = LocalDate.of(2026, 3, 4)
    private const val CYCLE_LENGTH = 14

    // 0=Wed,1=Thu,2=Fri,3=Sat(OFF),4=Sun,5=Mon,6=Tue,7-13=week off
    private val workPositions = setOf(0, 1, 2, 4, 5, 6)

    fun isWorkDay(date: LocalDate): Boolean {
        val diff = ChronoUnit.DAYS.between(anchorDate, date)
        val pos = Math.floorMod(diff, CYCLE_LENGTH.toLong()).toInt()
        return pos in workPositions
    }

    /** Same rule as the iOS app: when swapped, you work the other week (Saturdays still off). */
    fun isWorkDay(date: LocalDate, swapped: Boolean): Boolean {
        val isSaturday = date.dayOfWeek == DayOfWeek.SATURDAY
        return if (swapped) !isSaturday && !isWorkDay(date) else isWorkDay(date)
    }
}

// UK Bank Holidays (England & Wales)
object UKBankHolidays {
    private val dates: Set<String> = setOf(
        // 2025
        "2025-01-01", // New Year's Day
        "2025-04-18", // Good Friday
        "2025-04-21", // Easter Monday
        "2025-05-05", // Early May bank holiday
        "2025-05-26", // Spring bank holiday
        "2025-08-25", // Summer bank holiday
        "2025-12-25", // Christmas Day
        "2025-12-26", // Boxing Day
        // 2026
        "2026-01-01", // New Year's Day
        "2026-04-03", // Good Friday
        "2026-04-06", // Easter Monday
        "2026-05-04", // Early May bank holiday
        "2026-05-25", // Spring bank holiday
        "2026-08-31", // Summer bank holiday
        "2026-12-25", // Christmas Day
        "2026-12-28", // Boxing Day (substitute)
        // 2027
        "2027-01-01", // New Year's Day
        "2027-03-26", // Good Friday
        "2027-03-29", // Easter Monday
        "2027-05-03", // Early May bank holiday
        "2027-05-31", // Spring bank holiday
        "2027-08-30", // Summer bank holiday
        "2027-12-27", // Christmas Day (substitute)
        "2027-12-28", // Boxing Day (substitute)
    )

    fun isBankHoliday(date: LocalDate): Boolean = date.toString() in dates
}
