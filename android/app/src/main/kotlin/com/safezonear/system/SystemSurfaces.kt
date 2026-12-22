package com.safezonear.system

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.app.StatusBarManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.util.SizeF
import android.widget.RemoteViews
import androidx.annotation.LayoutRes
import com.safezonear.R
import com.safezonear.app.MainActivity

/** Opens the app on one of the emergency actions it shares with its shortcuts. */
private fun Context.launch(action: String): PendingIntent = PendingIntent.getActivity(
    this, 0, Intent(this, MainActivity::class.java).setAction(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
)

/** A widget with one layout for narrow and one for wide sizes. Its content never changes by itself. */
abstract class TwoSizeWidget(private val wideFrom: Float) : AppWidgetProvider() {
    protected abstract fun views(context: Context, isWide: Boolean): RemoteViews

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = ids.forEach { show(context, manager, it) }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, options: Bundle) {
        // From Android 12 the launcher picks the size itself.
        if (Build.VERSION.SDK_INT < 31) show(context, manager, id)
    }

    private fun show(context: Context, manager: AppWidgetManager, id: Int) {
        val views = if (Build.VERSION.SDK_INT >= 31) {
            RemoteViews(mapOf(SizeF(40f, 40f) to views(context, false), SizeF(wideFrom, 40f) to views(context, true)))
        } else {
            views(context, manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH) >= wideFrom)
        }
        manager.updateAppWidget(id, views)
    }

    protected fun layout(context: Context, @LayoutRes id: Int) = RemoteViews(context.packageName, id)
}

/** "I'm Safe" and "I Need Help": each writes a text to the emergency contacts for the user to send. */
class CheckInWidget : TwoSizeWidget(wideFrom = 220f) {
    override fun views(context: Context, isWide: Boolean) = layout(context, if (isWide) R.layout.widget_check_in_wide else R.layout.widget_check_in_narrow).apply {
        setTextViewText(R.id.safe_title, context.getString(R.string.im_safe_2))
        setTextViewText(R.id.help_title, context.getString(R.string.i_need_help_2))
        if (isWide) {
            setTextViewText(R.id.heading, context.getString(R.string.let_your_people_know))
            setTextViewText(R.id.note, context.getString(R.string.widget_note))
        }
        setOnClickPendingIntent(R.id.safe, context.launch(MainActivity.ACTION_IM_SAFE))
        setOnClickPendingIntent(R.id.help, context.launch(MainActivity.ACTION_NEED_HELP))
    }
}

/** One tap to Drop, Cover, and Hold On guidance. */
class EarthquakeWidget : TwoSizeWidget(wideFrom = 130f) {
    override fun views(context: Context, isWide: Boolean) = layout(context, if (isWide) R.layout.widget_earthquake_wide else R.layout.widget_earthquake_small).apply {
        if (isWide) {
            setTextViewText(R.id.title, context.getString(R.string.earthquake_mode))
            setTextViewText(R.id.subtitle, context.getString(R.string.drop_cover_hold_on_2))
        } else {
            setContentDescription(android.R.id.background, context.getString(R.string.open_earthquake_mode))
        }
        setOnClickPendingIntent(android.R.id.background, context.launch(MainActivity.ACTION_EARTHQUAKE_MODE))
    }
}

/** Earthquake Mode in the quick settings, one swipe away from any screen. */
class EarthquakeTileService : TileService() {
    override fun onStartListening() {
        val tile = qsTile ?: return
        tile.label = getString(R.string.earthquake_mode)
        tile.state = Tile.STATE_ACTIVE
        tile.updateTile()
    }

    override fun onClick() {
        if (isLocked) unlockAndRun(::open) else open()
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(launch(MainActivity.ACTION_EARTHQUAKE_MODE))
        else @Suppress("DEPRECATION") startActivityAndCollapse(Intent(this, MainActivity::class.java).setAction(MainActivity.ACTION_EARTHQUAKE_MODE).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}

/** Offers to put the app's shortcuts where they help most, through Android's own dialogs. */
object SystemSurfaces {
    fun canPinWidgets(context: Context): Boolean = AppWidgetManager.getInstance(context)?.isRequestPinAppWidgetSupported == true
    val canAddTile: Boolean get() = Build.VERSION.SDK_INT >= 33

    fun pinCheckIn(context: Context) = pin(context, CheckInWidget::class.java)
    fun pinEarthquakeMode(context: Context) = pin(context, EarthquakeWidget::class.java)

    private fun pin(context: Context, widget: Class<*>) {
        AppWidgetManager.getInstance(context)?.requestPinAppWidget(ComponentName(context, widget), null, null)
    }

    fun addTile(context: Context) {
        if (Build.VERSION.SDK_INT < 33) return
        context.getSystemService(StatusBarManager::class.java)?.requestAddTileService(
            ComponentName(context, EarthquakeTileService::class.java), context.getString(R.string.earthquake_mode), Icon.createWithResource(context, R.drawable.ic_warning), context.mainExecutor,
        ) {}
    }

    /** Redraws widgets in the app's language, which may have changed since they were added. */
    fun refreshWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        for (widget in listOf(CheckInWidget(), EarthquakeWidget())) {
            val ids = manager.getAppWidgetIds(ComponentName(context, widget.javaClass))
            if (ids.isNotEmpty()) widget.onUpdate(context, manager, ids)
        }
    }
}
