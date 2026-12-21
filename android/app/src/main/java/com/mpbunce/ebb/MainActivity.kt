package com.mpbunce.ebb

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import com.mpbunce.ebb.ui.*

class MainActivity : ComponentActivity() {
    private val vm: EbbViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(window, false)
        setContent {
            EbbTheme {
                BackHandler(enabled = vm.screen != Screen.Home) { vm.screen = Screen.Home }
                when (vm.screen) {
                    Screen.Home -> HomeScreen(vm)
                    Screen.Apps -> AppsScreen(vm)
                    Screen.Habits -> HabitsScreen(vm)
                    Screen.Todo -> TodoScreen(vm)
                    Screen.Settings -> SettingsScreen(vm)
                }
                vm.pausing?.let { MindfulPause(it, onOpen = vm::continueAfterPause, onLetGo = vm::letGo) }
            }
        }
    }

    override fun onResume() { super.onResume(); vm.loadApps() }

    /** Pressing Home while Ebb is the home screen returns to the main page. */
    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        if (intent?.action == Intent.ACTION_MAIN) vm.screen = Screen.Home
    }
}
