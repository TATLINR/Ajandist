package com.tatlinr.ajandist

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import com.tatlinr.ajandist.data.PlannerViewModel
import com.tatlinr.ajandist.ui.AjandistApp
import com.tatlinr.ajandist.ui.theme.AjandistTheme

class MainActivity : ComponentActivity() {
    private val vm: PlannerViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            AjandistTheme {
                AjandistApp(vm = vm)
            }
        }
    }
}
