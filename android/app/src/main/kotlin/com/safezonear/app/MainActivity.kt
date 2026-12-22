package com.safezonear.app

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.safezonear.data.CheckInStatus
import com.safezonear.ui.AppTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        // After the screen is recreated the old intent is still attached; it was handled already.
        if (savedInstanceState == null) handle(intent)
        setContent { AppTheme { AppRoot() } }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handle(intent)
    }

    /** A widget, shortcut, or the quick settings tile asked for Earthquake Mode. */
    private fun handle(intent: Intent) {
        // Reopening from Recents replays the first intent; the earthquake isn't happening again.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        when (intent.action) {
            ACTION_EARTHQUAKE_MODE -> AppState.openEarthquakeMode()
            ACTION_IM_SAFE -> AppState.startCheckIn(CheckInStatus.Safe)
            ACTION_NEED_HELP -> AppState.startCheckIn(CheckInStatus.NeedHelp)
        }
    }

    companion object {
        const val ACTION_EARTHQUAKE_MODE = "com.safezonear.EARTHQUAKE_MODE"
        const val ACTION_IM_SAFE = "com.safezonear.IM_SAFE"
        const val ACTION_NEED_HELP = "com.safezonear.NEED_HELP"
    }
}
