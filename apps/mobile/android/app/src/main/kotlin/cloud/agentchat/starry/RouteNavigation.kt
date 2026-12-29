package cloud.agentchat.starry

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri

internal class RouteNavigation private constructor(
    private val start: Place?,
    private val end: Place,
    private val mode: Mode,
) {
    private class Place(val lon: String, val lat: String, val name: String) {
        val latLon get() = "$lat,$lon"
        val amap get() = "$lon,$lat,$name"
        val baidu get() = "latlng:$latLon|name:$name"
    }

    private enum class Mode(val web: String, val amap: String, val baidu: String, val qq: String) {
        DRIVE("car", "0", "driving", "drive"),
        BUS("bus", "1", "transit", "bus"),
        WALK("walk", "2", "walking", "walk"),
        RIDE("ride", "3", "riding", "bike"),
    }

    companion object {
        private fun place(value: String?): Place? {
            val parts = value?.split(',', limit = 3) ?: return null
            if (parts.size != 3 || parts[2].isBlank()) return null
            val lon = parts[0].toDoubleOrNull() ?: return null
            val lat = parts[1].toDoubleOrNull() ?: return null
            if (lon !in -180.0..180.0 || lat !in -90.0..90.0) return null
            return Place(parts[0], parts[1], parts[2].replace('|', '｜'))
        }

        fun parse(value: String?): RouteNavigation? {
            val uri = Uri.parse(value ?: return null)
            if (uri.scheme != "https" || uri.authority != "uri.amap.com" ||
                uri.path != "/navigation" || uri.getQueryParameter("coordinate") != "gaode"
            ) return null
            val mode = Mode.values().firstOrNull { it.web == uri.getQueryParameter("mode") }
                ?: return null
            return RouteNavigation(
                uri.getQueryParameter("from")?.let { place(it) ?: return null },
                place(uri.getQueryParameter("to")) ?: return null,
                mode,
            )
        }
    }

    private fun target(pkg: String?, base: String, vararg params: Pair<String, String?>): Intent {
        val uri = Uri.parse(base).buildUpon()
        for ((key, value) in params) if (value != null) uri.appendQueryParameter(key, value)
        return Intent(Intent.ACTION_VIEW, uri.build()).setPackage(pkg)
    }

    // Direct launches avoid package visibility queries and the system chooser.
    fun open(activity: Activity): Boolean {
        val targets = listOf(
            target("com.autonavi.minimap", "amapuri://route/plan/",
                "sourceApplication" to "Starry", "dev" to "0", "t" to mode.amap,
                "slat" to start?.lat, "slon" to start?.lon, "sname" to start?.name,
                "dlat" to end.lat, "dlon" to end.lon, "dname" to end.name),
            target("com.baidu.BaiduMap", "baidumap://map/direction",
                "src" to "andr.cloud.agentchat.starry", "coord_type" to "gcj02", "mode" to mode.baidu,
                "origin" to (start?.baidu ?: "我的位置"), "destination" to end.baidu),
            target("com.tencent.map", "qqmap://map/routeplan",
                "referer" to "Starry", "type" to mode.qq,
                "from" to start?.name, "fromcoord" to start?.latLon,
                "to" to end.name, "tocoord" to end.latLon),
            target(null, "https://uri.amap.com/navigation",
                "from" to start?.amap, "to" to end.amap, "mode" to mode.web,
                "coordinate" to "gaode", "src" to "Starry", "callnative" to "0"),
        )
        for (intent in targets) {
            try {
                activity.startActivity(intent)
                return true
            } catch (_: ActivityNotFoundException) {
                continue
            } catch (_: SecurityException) {
                continue
            }
        }
        return false
    }
}
