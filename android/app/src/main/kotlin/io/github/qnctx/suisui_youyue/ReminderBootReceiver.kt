package io.github.qnctx.suisui_youyue

import android.content.Context
import android.content.Intent
import android.net.Uri
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray

class ReminderBootReceiver : ScheduledNotificationBootReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Plugin 23.0.4 re-arms every cached one-shot alarm, including past ones.
        // Prune our elapsed deadlines before delegating restoration to the plugin.
        val cacheKey = "scheduled_notifications"
        val prefs = context.getSharedPreferences(cacheKey, Context.MODE_PRIVATE)
        val cached = prefs.getString(cacheKey, null)
        if (cached != null) {
            val entries = JSONArray(cached)
            val future = JSONArray()
            val now = System.currentTimeMillis()
            for (index in 0 until entries.length()) {
                val entry = entries.getJSONObject(index)
                val payload = entry.optString("payload")
                val deadline = if (payload.startsWith("suisui/1/")) {
                    payload.removePrefix("suisui/1/").substringBefore('/').toLongOrNull()
                } else null
                if (deadline == null || deadline > now) {
                    future.put(entry)
                    entry.optString("sound").takeIf { it.isNotEmpty() }?.let {
                        grantToneRead(context, Uri.parse(it))
                    }
                }
            }
            if (future.length() != entries.length()) {
                prefs.edit().putString(cacheKey, future.toString()).apply()
            }
        }
        super.onReceive(context, intent)
    }
}
