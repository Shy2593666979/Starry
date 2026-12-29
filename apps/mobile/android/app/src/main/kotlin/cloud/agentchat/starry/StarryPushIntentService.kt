package cloud.agentchat.starry

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import com.igexin.sdk.GTIntentService
import com.igexin.sdk.message.GTCmdMessage
import com.igexin.sdk.message.GTNotificationMessage
import com.igexin.sdk.message.GTTransmitMessage

class StarryPushIntentService : GTIntentService() {
    override fun onReceiveServicePid(context: Context, pid: Int) = Unit

    override fun onReceiveClientId(context: Context, clientId: String) {
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            .edit()
            .putString(CLIENT_ID, clientId)
            .apply()
    }

    override fun onReceiveMessageData(context: Context, message: GTTransmitMessage) {
        val raw = message.payload ?: return
        val data = runCatching { JSONObject(String(raw, Charsets.UTF_8)) }.getOrNull() ?: return
        showMessage(context, data, message.isOffline)
    }

    override fun onReceiveOnlineState(context: Context, online: Boolean) =
        PushConnection.stateChanged(online)

    override fun onReceiveCommandResult(context: Context, message: GTCmdMessage) = Unit

    override fun onNotificationMessageArrived(
        context: Context,
        message: GTNotificationMessage,
    ) = Unit

    override fun onNotificationMessageClicked(
        context: Context,
        message: GTNotificationMessage,
    ) = Unit

    companion object {
        @Synchronized
        fun showMessage(context: Context, data: JSONObject, offline: Boolean) {
            if (data.optString("type") != "xingyu_portrait_v1") return
            val manager = context.getSystemService(NotificationManager::class.java)
            if (!manager.areNotificationsEnabled()) return
            val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            if (!prefs.getBoolean("active", false)) return
            val kind = data.optString("kind")
            val target = data.optString("target")
            if (!target.matches(Regex("[a-zA-Z0-9_-]{1,64}"))) return
            val route = if (kind == "group") "group:$target" else target
            val event = data.optString("event_id")
            val recent = prefs.getString("notified_events", "").orEmpty().split(',').filter { it.isNotEmpty() }
            if (event.isNotBlank() && event in recent) return
            val id = route.hashCode()
            val intent = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .setData(android.net.Uri.parse("xingyu://notification/$route"))
            if (kind == "role" || kind == "group") intent.putExtra("xingyu_conversation", route)
            val open = PendingIntent.getActivity(context, id, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val text = data.optString("body")
            val notification = NotificationCompat.Builder(context, "starry_companion")
                .setSmallIcon(R.drawable.ic_stat_xingyu)
                .setContentTitle(data.optString("title", "星语"))
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setCategory(NotificationCompat.CATEGORY_MESSAGE)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setDefaults(NotificationCompat.DEFAULT_ALL)
                .setSilent(offline && suppressReplayAlert())
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build()
            try {
                manager.notify("xingyu:$route", id, notification)
                if (event.isNotBlank()) {
                    prefs.edit().putString("notified_events", (recent + event).takeLast(128).joinToString(",")).apply()
                }
            } catch (_: SecurityException) {
                // Permission may have been withdrawn since the check above.
            }
        }
        private var lastReplayAt: Long? = null

        // The SDK can replay several conversations together after reconnecting.
        @Synchronized
        private fun suppressReplayAlert(): Boolean {
            val now = android.os.SystemClock.elapsedRealtime()
            val previous = lastReplayAt
            lastReplayAt = now
            return previous != null && now - previous < 10_000L
        }

        const val PREFERENCES = "starry_push"
        const val CLIENT_ID = "getui_client_id"
    }
}
