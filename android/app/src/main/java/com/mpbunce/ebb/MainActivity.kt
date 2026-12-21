package com.mpbunce.ebb

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import com.mpbunce.ebb.ui.*

class MainActivity : ComponentActivity() {
    private val vm: EbbViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        androidx.core.view.WindowCompat.setDecorFitsSystemWindows(window, false)
        setContent {
            EbbTheme(vm.theme) {
                when (vm.screen) {
                    Screen.Home -> HomeScreen(vm)
                    Screen.Launcher -> LauncherScreen(vm)
                    Screen.Settings -> { BackHandler { vm.goHome() }; SettingsScreen(vm) }
                }
                vm.pausing?.let { MindfulPause(it, onOpen = vm::continueAfterPause, onLetGo = vm::letGo) }
            }
        }
    }

    override fun onResume() { super.onResume(); vm.loadApps() }

    /** Pressing Home while Ebb is the home screen returns to the apps page. */
    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        if (intent?.action == Intent.ACTION_MAIN) vm.goHome()
    }
}
