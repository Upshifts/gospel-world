package org.upshifts.barak

import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.PlaybackException
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSourceException
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.TransferListener
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URL
import java.security.KeyStore
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.CipherOutputStream
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Songs kept for listening without internet.
 *
 * Each file is encrypted with its own key and lives in the app's private storage, so there is no MP3 to copy.
 * The keys, the account and the unsent plays are in one small file, sealed by a key that never leaves the
 * phone's own key store. A kept song plays only while its licence is current and the phone has checked in lately.
 */
object Offline {
    private const val ALIAS = "barak-offline"
    private const val SKEW = 10 * 60_000L
    private lateinit var app: Context
    private var state = JSONObject()
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val getting = LinkedHashMap<String, Int>()
    private var checking = false
    @Volatile var tell: ((JSONObject) -> Unit)? = null

    @Synchronized fun start(c: Context) {
        if (::app.isInitialized) return
        app = c.applicationContext
        state = runCatching { JSONObject(String(unseal(stateFile().readBytes()))) }.getOrElse { JSONObject() }
        // Files without a licence, or half finished, are of no use to anyone.
        folder().listFiles()?.forEach { if (it.name != "state" && !(it.name.endsWith(".b") && songs().has(it.name.removeSuffix(".b")))) it.delete() }
        finish()
    }

    private fun folder() = File(app.filesDir, "offline").apply { mkdirs() }
    private fun stateFile() = File(folder(), "state")
    private fun songFile(id: String) = File(folder(), "$id.b")
    private fun songs(): JSONObject = state.optJSONObject("songs") ?: JSONObject().also { state.put("songs", it) }
    private fun plays(): JSONArray = state.optJSONArray("plays") ?: JSONArray().also { state.put("plays", it) }

    private fun master(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build())
        }.generateKey()
    }
    private fun seal(b: ByteArray): ByteArray { val c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.ENCRYPT_MODE, master()); return c.iv + c.doFinal(b) }
    private fun unseal(b: ByteArray): ByteArray { val c = Cipher.getInstance("AES/GCM/NoPadding"); c.init(Cipher.DECRYPT_MODE, master(), GCMParameterSpec(128, b, 0, 12)); return c.doFinal(b, 12, b.size - 12) }
    @Synchronized private fun save() {
        val next = File(folder(), "state.new")
        next.writeBytes(seal(state.toString().toByteArray()))
        if (!next.renameTo(stateFile())) { stateFile().delete(); next.renameTo(stateFile()) }
    }

    /** Putting the phone's clock back does not make a licence last longer. */
    private fun clockIsSane() = System.currentTimeMillis() >= state.optLong("seen") - SKEW
    private fun touch(at: Long = System.currentTimeMillis()) { if (at > state.optLong("seen")) state.put("seen", at) }

    @Synchronized fun playable(id: String): Boolean {
        val s = songs().optJSONObject(id) ?: return false
        val now = System.currentTimeMillis()
        val ok = !s.optBoolean("paused") && clockIsSane() && now < s.optLong("expires") && now < s.optLong("recheck") && songFile(id).length() == s.optLong("size")
        if (ok && now - state.optLong("seen") > 3_600_000) { touch(now); runCatching { save() } }
        return ok
    }

    /** What the screens may know: never a key or the phone's secret. */
    @Synchronized fun view(error: String? = null): JSONObject {
        val out = JSONArray(); val now = System.currentTimeMillis()
        for (id in songs().keys()) {
            val s = songs().getJSONObject(id)
            val how = when { s.optBoolean("paused") -> "paused"; playable(id) -> "ok"; now >= s.optLong("expires") -> "ended"; else -> "check" }
            out.put(JSONObject().put("id", id).put("state", how).put("until", minOf(s.optLong("expires"), s.optLong("recheck"))).put("size", s.optLong("size")))
        }
        val o = JSONObject().put("type", "offline").put("songs", out).put("getting", JSONObject(getting as Map<*, *>))
        state.optJSONObject("phone")?.let { o.put("user", JSONObject().put("name", it.optString("name")).put("email", it.optString("email"))) }
        if (error != null) o.put("error", error)
        return o
    }
    private fun show(error: String? = null) { val v = view(error); main.post { tell?.invoke(v) } }

    // ---- the server ------------------------------------------------------------
    private class No(val why: String) : Exception(why)
    private fun ask(action: String, o: JSONObject = JSONObject()): JSONObject {
        o.put("action", action)
        state.optJSONObject("phone")?.let { if (action != "signup" && action != "login") o.put("device", it.getString("device")).put("secret", it.getString("secret")) }
        val c = try { (URL("https://${BuildConfig.HOST}/offline").openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"; doOutput = true; connectTimeout = 15_000; readTimeout = 30_000
            setRequestProperty("Content-Type", "application/json"); outputStream.use { it.write(o.toString().toByteArray()) }
        } } catch (e: IOException) { throw No("net") }
        try {
            val code = try { c.responseCode } catch (e: IOException) { throw No("net") }
            val body = (if (code == 200) c.inputStream else c.errorStream)?.bufferedReader()?.readText() ?: ""
            val j = runCatching { JSONObject(body) }.getOrElse { throw No(if (code >= 500) "server" else "net") }
            if (code != 200) throw No(j.optString("error", "server"))
            return j
        } finally { c.disconnect() }
    }
    private fun work(job: () -> Unit) = worker.execute {
        try { job() } catch (e: No) { if (e.why == "signin") { forgetPhone(); show("signin") } else show(e.why) } catch (e: Exception) { show("server") }
    }
    /** The account ended here or on another phone: the songs go with it. */
    @Synchronized private fun forgetPhone() {
        songs().keys().asSequence().toList().forEach { songFile(it).delete() }
        state.remove("phone"); state.remove("now"); state.put("songs", JSONObject()); state.put("plays", JSONArray()); getting.clear(); runCatching { save() }
    }

    fun join(o: JSONObject) = work {
        val r = ask(if (o.optBoolean("new")) "signup" else "login", JSONObject().put("name", o.optString("name")).put("email", o.optString("email")).put("password", o.optString("password")).put("phone", "${Build.MANUFACTURER} ${Build.MODEL}".trim()))
        synchronized(this) { forgetPhone(); state.put("phone", r); touch(); save() }
        show()
    }
    fun phones() = work { val r = ask("phones"); main.post { tell?.invoke(r.put("type", "phones")) } }
    fun removePhone(id: String) = work { ask("remove_phone", JSONObject().put("phone", id)); val r = ask("phones"); main.post { tell?.invoke(r.put("type", "phones")) } }
    fun leave(password: String?) = work {
        synchronized(this) { finish() }; runCatching { sendPlays() }
        if (password == null) { ask("signout") } else ask("delete_account", JSONObject().put("password", password))
        forgetPhone(); show()
    }

    fun keep(items: List<String>) {
        synchronized(this) { items.forEach { if (Songs.PUBLISHED_ID.matches(it) && !getting.containsKey(it) && !(songs().has(it) && playable(it))) getting[it] = 0 } }
        show()
        items.forEach { id -> worker.execute { if (synchronized(this) { getting.containsKey(id) }) get(id) } }
    }
    fun stopGetting() { synchronized(this) { getting.clear() }; show() }

    private fun get(id: String) {
        var error: String? = null
        val part = File(folder(), "$id.part")
        try {
            val lic = ask("issue", JSONObject().put("song", id))
            val size = lic.optLong("size")
            if (size <= 0 || folder().usableSpace < size + 50_000_000) throw No("space")
            val key = ByteArray(16).also(SecureRandom()::nextBytes); val iv = ByteArray(16).also(SecureRandom()::nextBytes)
            val hash = MessageDigest.getInstance("SHA-256")
            val from = link(id)
            val c = URL(from).openConnection() as HttpURLConnection
            c.connectTimeout = 15_000; c.readTimeout = 30_000
            try {
                if (c.responseCode != 200) throw No("server")
                var done = 0L; var shown = 0
                c.inputStream.use { inp ->
                    CipherOutputStream(part.outputStream().buffered(), cipher(Cipher.ENCRYPT_MODE, key, iv, 0)).use { out ->
                        val b = ByteArray(65_536)
                        while (true) {
                            val n = inp.read(b); if (n < 0) break
                            hash.update(b, 0, n); out.write(b, 0, n); done += n
                            if (done > size) throw No("server")
                            if (!synchronized(this) { getting.containsKey(id) }) return
                            val pc = (done * 100 / size).toInt(); if (pc >= shown + 10) { shown = pc; synchronized(this) { getting[id] = pc }; show() }
                        }
                    }
                }
                if (done != size || hash.digest().joinToString("") { "%02x".format(it) } != lic.optString("sha256")) throw No("server")
            } finally { c.disconnect() }
            synchronized(this) {
                if (!part.renameTo(songFile(id))) throw No("space")
                songs().put(id, JSONObject().put("key", b64(key)).put("iv", b64(iv)).put("size", size).put("licence", lic.getString("licence")).put("expires", time(lic.getString("expires"))).put("recheck", time(lic.getString("recheck"))))
                touch(); save()
            }
        } catch (e: No) {
            error = e.why
            if (e.why == "signin") forgetPhone()
            if (e.why in setOf("net", "space", "phones", "full", "signin")) synchronized(this) { getting.clear() } // the rest would fail the same way
        } catch (e: IOException) { error = "net"; synchronized(this) { getting.clear() } } catch (e: Exception) { error = "server" }
        finally { part.delete(); synchronized(this) { getting.remove(id) }; show(error) }
    }

    /** The same licence-checked, five-minute link that streaming uses. */
    fun link(id: String): String = opened(id).getString("url")
    fun opened(id: String): JSONObject {
        val c = URL("https://${BuildConfig.HOST}/play?song_id=$id").openConnection() as HttpURLConnection
        c.connectTimeout = 10_000; c.readTimeout = 10_000
        try {
            if (c.responseCode != 200) throw IOException("not available")
            return JSONObject(c.inputStream.bufferedReader().readText())
        } finally { c.disconnect() }
    }

    fun drop(ids: List<String>) {
        synchronized(this) { ids.forEach { songs().remove(it); songFile(it).delete(); getting.remove(it) }; runCatching { save() } }
        show(); check(true)
    }

    // ---- checking in -------------------------------------------------------------
    /** Renews, pauses or removes each kept song, and hands over plays made without internet. */
    @Synchronized fun check(now: Boolean = false) {
        if (!::app.isInitialized || state.optJSONObject("phone") == null || checking) return
        val last = state.optLong("checked"); val t = System.currentTimeMillis()
        if (!now && plays().length() == 0 && t > last && t - last < 6 * 3_600_000L) return
        checking = true
        worker.execute {
            try {
                sendPlays()
                val held = synchronized(this) { JSONArray(songs().keys().asSequence().toList()) }
                val r = ask("check", JSONObject().put("songs", held))
                synchronized(this) {
                    val a = r.getJSONArray("songs")
                    for (i in 0 until a.length()) {
                        val x = a.getJSONObject(i); val id = x.getString("song"); val s = songs().optJSONObject(id) ?: continue
                        when (x.getString("state")) {
                            "keep" -> s.put("paused", false).put("expires", time(x.getString("expires"))).put("recheck", time(x.getString("recheck")))
                            "pause" -> s.put("paused", true)
                            else -> { songs().remove(id); songFile(id).delete() }
                        }
                    }
                    state.put("checked", System.currentTimeMillis()); state.put("seen", time(r.getString("now"))); save()
                }
                show()
            } catch (e: No) { if (e.why == "signin") { forgetPhone(); show("signin") } } catch (e: Exception) { /* tried again next time */ }
            finally { synchronized(this) { checking = false } }
        }
    }
    private fun sendPlays() {
        while (true) {
            val some = synchronized(this) { JSONArray((0 until minOf(plays().length(), 200)).map { plays().getJSONObject(it) }) }
            if (some.length() == 0) return
            val held = synchronized(this) { JSONArray(songs().keys().asSequence().toList()) }
            ask("check", JSONObject().put("songs", held).put("plays", some))
            synchronized(this) { state.put("plays", JSONArray((some.length() until plays().length()).map { plays().getJSONObject(it) })); save() }
        }
    }
    /**
     * A play from a kept song. Saved each time it pauses, so closing the app loses nothing, and
     * queued once it is over. The server decides whether it counts.
     */
    @Synchronized fun played(id: String, started: Long, ms: Long, over: Boolean) {
        if (state.optJSONObject("phone") == null) return
        val now = state.optJSONObject("now")
        if (now != null && (now.optString("song") != id || now.optLong("started") != started)) finish()
        if (ms >= 5_000) state.put("now", (state.optJSONObject("now") ?: JSONObject().put("id", UUID.randomUUID().toString()).put("song", id).put("started", started)).put("ms", ms))
        if (over) finish()
        touch(); runCatching { save() }
    }
    private fun finish() { state.optJSONObject("now")?.let { if (plays().length() < 5_000) plays().put(it) }; state.remove("now") }

    // ---- reading -------------------------------------------------------------------
    private fun b64(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP)
    private fun time(s: String): Long {
        val m = Regex("^(\\d{4}-\\d\\d-\\d\\d)[T ](\\d\\d:\\d\\d:\\d\\d)(?:\\.\\d+)?(Z|[+-]\\d\\d:?\\d\\d|[+-]\\d\\d)$").find(s) ?: throw IllegalArgumentException("time")
        val zone = m.groupValues[3].let { if (it == "Z") "+0000" else it.replace(":", "").padEnd(5, '0') }
        return java.text.SimpleDateFormat("yyyy-MM-dd HH:mm:ssZ", java.util.Locale.US).parse("${m.groupValues[1]} ${m.groupValues[2]}$zone")!!.time
    }
    /** AES in counter mode can start at any 16-byte block, so seeking does not read the whole file. */
    private fun cipher(mode: Int, key: ByteArray, iv: ByteArray, block: Long): Cipher {
        val at = java.math.BigInteger(1, iv).add(java.math.BigInteger.valueOf(block)).toByteArray()
        val v = ByteArray(16); for (i in 0 until 16) { val j = at.size - 1 - i; if (j >= 0) v[15 - i] = at[j] }
        return Cipher.getInstance("AES/CTR/NoPadding").apply { init(mode, SecretKeySpec(key, "AES"), IvParameterSpec(v)) }
    }
    class Opened(val file: RandomAccessFile, val cipher: Cipher, val left: Long)
    fun openAt(id: String, position: Long): Opened? {
        val s = synchronized(this) { if (playable(id)) JSONObject(songs().getJSONObject(id).toString()) else null } ?: return null
        val size = s.getLong("size"); if (position > size) throw DataSourceException(PlaybackException.ERROR_CODE_IO_READ_POSITION_OUT_OF_RANGE)
        val f = RandomAccessFile(songFile(id), "r")
        try {
            val c = cipher(Cipher.DECRYPT_MODE, Base64.decode(s.getString("key"), Base64.NO_WRAP), Base64.decode(s.getString("iv"), Base64.NO_WRAP), position / 16)
            f.seek(position - position % 16)
            val skip = ByteArray((position % 16).toInt()); f.readFully(skip); c.update(skip)
            return Opened(f, c, size - position)
        } catch (e: Exception) { f.close(); throw IOException(e) }
    }
}

/** Reads "barak://song/<id>" from the kept copy when there is a current one, and from the internet otherwise. */
@OptIn(UnstableApi::class)
class SongSource(private val other: DataSource, private val onOpen: (String, String?) -> Unit) : DataSource {
    private var kept: Offline.Opened? = null
    private var left = 0L
    private var at: Uri? = null
    private var raw = ByteArray(0)

    override fun addTransferListener(l: TransferListener) = other.addTransferListener(l)
    override fun open(spec: DataSpec): Long {
        if (spec.uri.scheme != "barak") return other.open(spec)
        val id = spec.uri.lastPathSegment ?: throw IOException("song")
        val k = Offline.openAt(id, spec.position)
        if (k == null) {
            val o = Offline.opened(id)
            onOpen(id, o.optString("ticket"))
            return other.open(spec.withUri(Uri.parse(o.getString("url"))))
        }
        onOpen(id, null)
        kept = k; at = spec.uri
        left = if (spec.length == C.LENGTH_UNSET.toLong()) k.left else minOf(spec.length, k.left)
        return left
    }
    override fun read(b: ByteArray, offset: Int, length: Int): Int {
        val k = kept ?: return other.read(b, offset, length)
        if (length == 0) return 0
        if (left == 0L) return C.RESULT_END_OF_INPUT
        val want = minOf(length.toLong(), left, 65_536L).toInt()
        if (raw.size < want) raw = ByteArray(want)
        val n = k.file.read(raw, 0, want); if (n < 0) throw IOException("short")
        val got = k.cipher.update(raw, 0, n, b, offset)
        if (got != n) throw IOException("cipher")
        left -= n
        return n
    }
    override fun getUri(): Uri? = if (kept != null) at else other.uri
    override fun getResponseHeaders(): Map<String, List<String>> = if (kept != null) emptyMap() else other.responseHeaders
    override fun close() { val k = kept; kept = null; at = null; if (k != null) k.file.close() else other.close() }
}
