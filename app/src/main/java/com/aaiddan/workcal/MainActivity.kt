package com.aaiddan.workcal

import android.graphics.Color
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import com.aaiddan.workcal.widget.WidgetUpdater

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        // Opening the app also brings widgets up to date (e.g. after midnight).
        WidgetUpdater.refresh(this)

        setContent {
            val state = remember { AppState(applicationContext) }
            val light = state.isLightMode

            // Dark status-bar icons in light mode, light icons in dark mode.
            LaunchedEffect(light) {
                val style = if (light) {
                    SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
                } else {
                    SystemBarStyle.dark(Color.TRANSPARENT)
                }
                enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
            }

            MaterialTheme(colorScheme = if (light) lightColorScheme() else darkColorScheme()) {
                CalendarScreen(state)
            }
        }
    }
}
