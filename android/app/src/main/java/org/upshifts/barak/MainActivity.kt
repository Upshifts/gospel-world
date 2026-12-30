package org.upshifts.barak

import android.Manifest
import android.annotation.SuppressLint
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.graphics.Color
import android.net.ConnectivityManager
import android.net.Network
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import android.view.HapticFeedbackConstants
import android.view.ViewGroup
import android.webkit.ServiceWorkerClient
import android.webkit.ServiceWorkerController
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Button
import android.widget.FrameLayout
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.SystemBarStyle
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.IntentSenderRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import com.google.common.util.concurrent.ListenableFuture
import org.json.JSONArray
import org.json.JSONObject
import java.util.concurrent.Executors

/** Shows the app's screens and lets them, and only them, use the phone's music and player. */
class MainActivity : ComponentActivity() {
    private val origin = "https://${BuildConfig.HOST}"
    private lateinit var web: WebView
    private lateinit var frame: FrameLayout
    private var edges = JSONObject()
    private var page: JavaScriptReplyProxy? = null
    private var link: ListenableFuture<MediaController>? = null
    private var player: MediaController? = null
    private val waiting = ArrayDeque<JSONObject>()
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    @Volatile private var scan = 0
    @Volatile private var offline = false
    private var picking: ValueCallback<Array<Uri>>? = null

    private val askMusic = registerForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        if (ok) sendSongs() else send(JSONObject().put("type", "denied"))
    }
    private val pickPhoto = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) {
        picking?.onReceiveValue(WebChromeClient.FileChooserParams.parseResult(it.resultCode, it.data)); picking = null
    }
    private var deleting: List<String> = emptyList()
    private val askToDelete = registerForActivityResult(ActivityResultContracts.StartIntentSenderForResult()) {
        if (it.resultCode == RESULT_OK) deleted(deleting)
        deleting = emptyList()
    }
    private val askToWrite = registerForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        if (ok) deleteFiles(deleting)
        deleting = emptyList()
    }
    private val rescan = Runnable { if (Songs.allowed(this)) sendSongs() }
    // New downloads and deleted files show up by themselves.
    private val watcher = object : ContentObserver(main) {
        override fun onChange(self: Boolean) { main.removeCallbacks(rescan); main.postDelayed(rescan, 1500) }
    }

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(saved: Bundle?) {
        super.onCreate(saved)
        if (tooOld()) return
        enableEdgeToEdge(SystemBarStyle.dark(Color.TRANSPARENT), SystemBarStyle.dark(Color.TRANSPARENT))
        web = WebView(this)
        web.setBackgroundColor(getColor(R.color.ink))
        frame = FrameLayout(this)
        frame.addView(web, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        setContentView(frame)
        // The screens run edge to edge and leave the room themselves; only the keyboard pushes them up.
        ViewCompat.setOnApplyWindowInsetsListener(frame) { v, insets ->
            val i = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            val keys = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
            v.setPadding(i.left, 0, i.right, keys)
            val scale = resources.displayMetrics.density
            edges = JSONObject().put("type", "edges").put("top", (i.top / scale).toInt()).put("bottom", if (keys > 0) 0 else (i.bottom / scale).toInt())
            send(edges)
            WindowInsetsCompat.CONSUMED
        }
        wear(getPreferences(MODE_PRIVATE).getString("bg", "") ?: "", false)
        web.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            mediaPlaybackRequiresUserGesture = false
            allowFileAccess = false
            allowContentAccess = false
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldInterceptRequest(v: WebView, r: WebResourceRequest) = local(r)
            // Barak's own pages open here. Any other secure link a person taps opens in their browser.
            override fun shouldOverrideUrlLoading(v: WebView, r: WebResourceRequest): Boolean {
                if (r.url.scheme == "https" && r.url.host == BuildConfig.HOST) return false
                if (r.url.scheme == "https" && r.isForMainFrame) runCatching { startActivity(Intent(Intent.ACTION_VIEW, r.url)) }
                return true
            }
            override fun onReceivedError(v: WebView, r: WebResourceRequest, e: WebResourceError) {
                if (r.isForMainFrame && !offline) { offline = true; v.post { v.loadUrl("$origin/") } }
            }
        }
        web.webChromeClient = object : WebChromeClient() {
            override fun onShowFileChooser(v: WebView, done: ValueCallback<Array<Uri>>, p: FileChooserParams): Boolean {
                picking?.onReceiveValue(null); picking = done
                return runCatching { pickPhoto.launch(p.createIntent()) }.onFailure { picking = null }.isSuccess
            }
        }
        ServiceWorkerController.getInstance().setServiceWorkerClient(object : ServiceWorkerClient() {
            override fun shouldInterceptRequest(r: WebResourceRequest) = local(r)
        })
        if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
            WebViewCompat.addWebMessageListener(web, "PhoneMusic", setOf(origin)) { _, message, _, isMainFrame, reply ->
                if (isMainFrame) { if (page == null || page !== reply) { page = reply; if (edges.length() > 0) send(edges) }; message.data?.let { text -> runCatching { JSONObject(text) }.getOrNull()?.let(::receive) } }
            }
        }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() { if (web.canGoBack()) web.goBack() else moveTaskToBack(true) }
        })
        contentResolver.registerContentObserver(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, true, watcher)
        link = MediaController.Builder(this, SessionToken(this, ComponentName(this, PlayerService::class.java))).buildAsync().also { f ->
            f.addListener({
                player = runCatching { f.get() }.getOrNull()?.also { it.addListener(events) }
                while (waiting.isNotEmpty()) receive(waiting.removeFirst())
            }, mainExecutor)
        }
        Offline.start(this)
        Offline.tell = { send(it) }
        getSystemService(ConnectivityManager::class.java).registerDefaultNetworkCallback(online)
        web.loadUrl("$origin/")
    }
    private val online = object : ConnectivityManager.NetworkCallback() { override fun onAvailable(n: Network) { main.postDelayed({ Offline.check() }, 3000) } }

    /** The screens are drawn by the phone's own WebView. A very old one would only show a blank page, so say so and offer the update. */
    private fun tooOld(): Boolean {
        val view = WebViewCompat.getCurrentWebViewPackage(this)
        val version = view?.versionName?.substringBefore('.')?.toIntOrNull() ?: 0
        if (version >= 111 && WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) return false
        setContentView(R.layout.update)
        findViewById<Button>(R.id.update).setOnClickListener {
            val id = view?.packageName ?: "com.google.android.webview"
            runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$id"))) }
                .onFailure { runCatching { startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$id"))) } }
        }
        return true
    }

    override fun onRestart() {
        super.onRestart()
        if (!::web.isInitialized) recreate() // back from updating
    }

    override fun onDestroy() {
        if (!::web.isInitialized) { worker.shutdown(); super.onDestroy(); return }
        contentResolver.unregisterContentObserver(watcher)
        Offline.tell = null
        runCatching { getSystemService(ConnectivityManager::class.java).unregisterNetworkCallback(online) }
        main.removeCallbacksAndMessages(null)
        scan++
        worker.shutdown()
        link?.let { MediaController.releaseFuture(it) }
        page = null
        web.destroy()
        super.onDestroy()
    }

    /** Song photos, and the built-in copy of the screens when there is no internet on the first start. */
    private fun local(r: WebResourceRequest): WebResourceResponse? {
        if (r.url.host != BuildConfig.HOST) return null
        val path = r.url.path ?: return null
        if (path.startsWith("/__art/")) {
            val file = Songs.artFile(this, path.removePrefix("/__art/"))
            return if (file != null && file.exists()) WebResourceResponse("image/jpeg", null, file.inputStream())
            else WebResourceResponse("text/plain", "utf-8", 404, "Not Found", emptyMap(), "".byteInputStream())
        }
        if (!offline) return null
        val (name, type) = when (path) {
            "/" -> "index.html" to "text/html"
            "/app.js" -> "app.js" to "application/javascript"
            "/icon-512.png" -> "icon-512.png" to "image/png"
            else -> return null
        }
        return WebResourceResponse(type, if (type == "image/png") null else "utf-8", assets.open("web/$name"))
    }

    /** The theme's background behind everything, and clock and battery icons that can be read on it. */
    private fun wear(bg: String, darkIcons: Boolean) {
        val colour = if (Regex("^#[0-9a-f]{6}$").matches(bg)) Color.parseColor(bg) else getColor(R.color.ink)
        frame.setBackgroundColor(colour); web.setBackgroundColor(colour)
        WindowCompat.getInsetsController(window, frame).apply { isAppearanceLightStatusBars = darkIcons; isAppearanceLightNavigationBars = Color.luminance(colour) > 0.5f }
    }

    private fun send(o: JSONObject) { page?.let { runCatching { it.postMessage(o.toString()) } } }

    private fun sendSongs() {
        val mine = ++scan
        val app = applicationContext
        worker.execute {
            val songs = runCatching { Songs.list(app) }.getOrElse { JSONArray() }
            main.post { if (mine == scan) send(JSONObject().put("type", "songs").put("songs", songs).put("delete", if (Build.VERSION.SDK_INT >= 30) "system" else "app")) }
            Songs.readArt(app, songs, { mine != scan }) { art -> main.post { send(JSONObject().put("type", "art").put("art", art)) } }
        }
    }

    private fun askForMusic() {
        val asked = getPreferences(MODE_PRIVATE)
        // After two refusals Android no longer shows its question, so the only way left is the app's settings page.
        if (asked.getBoolean("asked", false) && !shouldShowRequestPermissionRationale(Songs.permission)) {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
            send(JSONObject().put("type", "denied"))
        } else {
            asked.edit().putBoolean("asked", true).apply()
            askMusic.launch(Songs.permission)
        }
    }

    /** From Android 11 the system shows its own question and does the deleting. Before that the page has already asked. */
    private fun delete(ids: List<String>) {
        if (ids.isEmpty()) return
        deleting = ids
        if (Build.VERSION.SDK_INT >= 30) {
            val request = MediaStore.createDeleteRequest(contentResolver, ids.mapNotNull(Songs::uri))
            askToDelete.launch(IntentSenderRequest.Builder(request.intentSender).build())
        } else if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED) {
            deleteFiles(ids); deleting = emptyList()
        } else askToWrite.launch(Manifest.permission.WRITE_EXTERNAL_STORAGE)
    }

    private fun deleteFiles(ids: List<String>) =
        deleted(ids.filter { id -> Songs.uri(id)?.let { runCatching { contentResolver.delete(it, null, null) > 0 }.getOrDefault(false) } == true })

    private fun deleted(ids: List<String>) { if (ids.isNotEmpty()) send(JSONObject().put("type", "deleted").put("ids", JSONArray(ids))) }

    override fun onResume() {
        super.onResume()
        if (!::web.isInitialized) return
        if (page != null && Songs.allowed(this)) { main.removeCallbacks(rescan); main.post(rescan) }
        Offline.check()
        state()
    }

    private fun ids(o: JSONObject) = o.getJSONArray("ids").let { a -> (0 until minOf(a.length(), 1000)).map { a.getString(it) }.filter(Songs.PUBLISHED_ID::matches) }

    private fun receive(o: JSONObject) {
        val what = o.optString("do")
        if (what == "scan") {
            when { Songs.allowed(this) -> sendSongs(); o.optBoolean("ask") -> askForMusic(); else -> send(JSONObject().put("type", "denied")) }
            return
        }
        if (what == "bars") {
            val bg = o.optString("bg")
            wear(bg, o.optBoolean("dark")); getPreferences(MODE_PRIVATE).edit().putString("bg", bg).apply()
            return
        }
        if (what == "buzz") { web.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS); return }
        when (what) {
            "offline" -> { send(Offline.view()); return }
            "join" -> { Offline.join(o); return }
            "keep" -> { Offline.keep(ids(o)); return }
            "unkeep" -> { Offline.drop(ids(o)); return }
            "stopkeep" -> { Offline.stopGetting(); return }
            "checkkept" -> { Offline.check(true); return }
            "phones" -> { Offline.phones(); return }
            "dropphone" -> { Offline.removePhone(o.getString("id")); return }
            "leave" -> { Offline.leave(if (o.has("password")) o.getString("password") else null); return }
        }
        if (what == "delete") {
            val a = o.getJSONArray("ids")
            delete((0 until minOf(a.length(), 1000)).map { a.getString(it) }.filter { Songs.uri(it) != null })
            return
        }
        val p = player ?: run { if (link?.isDone != true) waiting.addLast(o); return }
        when (what) {
            "queue" -> {
                p.repeatMode = repeat(o.optInt("repeat"))
                p.setMediaItems(items(o), o.getInt("index"), o.optLong("time"))
                p.prepare(); p.play()
            }
            "around" -> { // a new order for the queue, without interrupting the song that is playing
                val all = items(o); val at = o.getInt("index")
                if (at !in all.indices || p.currentMediaItem?.mediaId != all[at].mediaId) return
                val now = p.currentMediaItemIndex
                if (now + 1 < p.mediaItemCount) p.removeMediaItems(now + 1, p.mediaItemCount)
                if (now > 0) p.removeMediaItems(0, now)
                p.addMediaItems(all.subList(at + 1, all.size))
                p.addMediaItems(0, all.subList(0, at))
            }
            "jump" -> {
                val at = o.getInt("index")
                if (at >= p.mediaItemCount) { send(JSONObject().put("type", "empty")); return }
                p.seekTo(at, o.optLong("time")); p.prepare(); p.play()
            }
            "play" -> if (p.mediaItemCount == 0) send(JSONObject().put("type", "empty")) else { p.prepare(); p.play() }
            "pause" -> p.pause()
            "seek" -> p.seekTo(o.optLong("time"))
            "repeat" -> p.repeatMode = repeat(o.optInt("repeat"))
            "stop" -> { p.stop(); p.clearMediaItems() }
            "state" -> if (p.mediaItemCount > 0) state(everything = true)
        }
    }

    private fun repeat(n: Int) = when (n) { 1 -> Player.REPEAT_MODE_ALL; 2 -> Player.REPEAT_MODE_ONE; else -> Player.REPEAT_MODE_OFF }

    private fun items(o: JSONObject): List<MediaItem> {
        val a = o.getJSONArray("items")
        val icon = Uri.parse("android.resource://$packageName/${R.drawable.icon_layer}")
        return (0 until a.length()).map { i ->
            val s = a.getJSONObject(i); val id = s.getString("id")
            val art = Songs.artFile(this, id)?.takeIf { it.exists() }?.let(Uri::fromFile) ?: icon
            MediaItem.Builder().setMediaId(id).setMediaMetadata(
                MediaMetadata.Builder().setTitle(s.optString("title")).setArtist(s.optString("who"))
                    .setAlbumTitle(s.optString("alb").ifEmpty { null }).setArtworkUri(art).build()
            ).build()
        }
    }

    private val events = object : Player.Listener {
        override fun onEvents(p: Player, e: Player.Events) {
            if (e.containsAny(Player.EVENT_PLAY_WHEN_READY_CHANGED, Player.EVENT_PLAYBACK_STATE_CHANGED, Player.EVENT_MEDIA_ITEM_TRANSITION,
                    Player.EVENT_POSITION_DISCONTINUITY, Player.EVENT_TIMELINE_CHANGED, Player.EVENT_IS_PLAYING_CHANGED)) state()
        }
        override fun onPlayerError(error: PlaybackException) =
            state(error = if (error.errorCode == PlaybackException.ERROR_CODE_IO_NETWORK_CONNECTION_FAILED) "net" else "song")
    }

    private fun state(everything: Boolean = false, error: String? = null) {
        val p = player ?: return
        val id = p.currentMediaItem?.mediaId ?: return
        val o = JSONObject().put("type", "state").put("index", p.currentMediaItemIndex).put("id", id)
            .put("playing", p.playWhenReady && error == null).put("busy", p.playWhenReady && p.playbackState == Player.STATE_BUFFERING)
            .put("time", p.currentPosition).put("len", p.duration.takeIf { it != C.TIME_UNSET } ?: 0L)
        if (error != null) o.put("error", error)
        if (everything) {
            o.put("ids", JSONArray((0 until p.mediaItemCount).map { p.getMediaItemAt(it).mediaId }))
            o.put("repeat", when (p.repeatMode) { Player.REPEAT_MODE_ALL -> 1; Player.REPEAT_MODE_ONE -> 2; else -> 0 })
        }
        send(o)
    }
}
