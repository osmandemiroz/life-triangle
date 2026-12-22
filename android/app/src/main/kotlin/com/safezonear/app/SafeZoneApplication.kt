package com.safezonear.app

import android.app.Application
import android.content.Context
import com.safezonear.L10n
import com.safezonear.data.AppDatabase
import com.safezonear.data.ChecklistStore
import com.safezonear.data.EmergencyPlan
import com.safezonear.data.KeyValueStore
import com.safezonear.data.Prefs
import com.safezonear.data.RoomPhotos
import com.safezonear.data.RoomStore
import com.safezonear.data.Settings
import com.safezonear.services.ArSupport
import com.safezonear.services.Haptics
import com.safezonear.services.ProStore
import com.safezonear.services.Torch
import com.safezonear.services.open
import com.safezonear.system.SystemSurfaces
import java.io.File
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** What the screens work with, made once when the app starts. */
object Services {
    lateinit var rooms: RoomStore
        private set
    lateinit var checklist: ChecklistStore
        private set
    lateinit var plan: EmergencyPlan
        private set
    lateinit var haptics: Haptics
        private set
    lateinit var torch: Torch
        private set
    val pro = ProStore()

    fun start(context: Context, inMemory: Boolean = false) {
        L10n.attach(context)
        Prefs.store = if (inMemory) KeyValueStore.InMemory() else KeyValueStore.Shared(context)
        Settings.reload()
        val database = AppDatabase.open(context, inMemory)
        rooms = RoomStore(database, RoomPhotos(File(context.filesDir, if (inMemory) "test-photos" else "photos")))
        checklist = ChecklistStore(database)
        plan = EmergencyPlan(Prefs.store)
        haptics = Haptics(context)
        torch = Torch(context)
    }
}

class SafeZoneApplication : Application() {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    override fun onCreate() {
        super.onCreate()
        Services.start(this)
        scope.launch { Services.rooms.load() }
        scope.launch { Services.checklist.load() }
        scope.launch { ArSupport.refresh(this@SafeZoneApplication) }
        Services.pro.configure(this)
        // Widgets keep the text they were added with; the app's language may have changed since.
        scope.launch(Dispatchers.Default) { runCatching { SystemSurfaces.refreshWidgets(this@SafeZoneApplication) } }
    }
}
