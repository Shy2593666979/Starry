package cloud.agentchat.starry

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.igexin.sdk.PushManager

/** Runs in the main process alongside StarryPushIntentService. */
internal object PushConnection {
    private val handler = Handler(Looper.getMainLooper())
    private val delays = longArrayOf(5000, 15000, 30000, 60000)
    private var app: Context? = null
    private var foreground = false
    private var attempt = 0
    private var listening = false
    private val network = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            handler.post { if (foreground) checkSoon() }
        }
    }

    fun start(context: Context) {
        if (app != null) return
        app = context.applicationContext
        if (Build.VERSION.SDK_INT >= 24) {
            listening = runCatching {
                app!!.getSystemService(ConnectivityManager::class.java)
                    .registerDefaultNetworkCallback(network)
            }.isSuccess
        }
        if (foreground) checkSoon()
    }

    fun stop() {
        val context = app ?: return
        app = null
        handler.removeCallbacks(probe)
        if (listening) runCatching {
            context.getSystemService(ConnectivityManager::class.java)
                .unregisterNetworkCallback(network)
        }
        listening = false
    }

    fun setVisible(visible: Boolean) {
        foreground = visible
        if (visible && app != null) checkSoon() else handler.removeCallbacks(probe)
    }

    private fun checkSoon() {
        attempt = 0
        handler.removeCallbacks(probe)
        handler.postDelayed(probe, 1500)
    }

    fun stateChanged(online: Boolean) {
        handler.post {
            if (app == null || !foreground) return@post
            if (online) {
                handler.removeCallbacks(probe)
                attempt = 0
            } else if (attempt == 0) {
                handler.removeCallbacks(probe)
                scheduleRetry()
            }
        }
    }

    private fun scheduleRetry() {
        if (attempt < delays.size) handler.postDelayed(probe, delays[attempt++])
    }

    private val probe = Runnable {
        val context = app ?: return@Runnable
        if (!foreground) return@Runnable
        val sdk = PushManager.getInstance()
        runCatching {
            if (attempt > 0 && sdk.isPushTurnedOn(context)) {
                sdk.initialize(context, StarryPushService::class.java)
            }
            // Only the asynchronous callback confirms the CID is online.
            sdk.queryPushOnLine(context)
        }
        scheduleRetry()
    }
}
