package org.upshifts.barak

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/** The music already on the phone. Everything here is read on the phone and stays on it. */
object Songs {
    private const val PREFIX = "phone-m"
    private val PHONE_ID = Regex("^phone-m(\\d{1,18})$")
    val PUBLISHED_ID = Regex("^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$", RegexOption.IGNORE_CASE)
    private val NOT_MUSIC = Regex("/(whatsapp voice notes|ringtones|notifications|alarms|recordings?|call ?recordings?|voice ?recorder|callrecord\\w*)/", RegexOption.IGNORE_CASE)

    val permission: String
        get() = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE

    fun allowed(c: Context) = c.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    fun uri(id: String): Uri? = PHONE_ID.find(id)?.let {
        ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, it.groupValues[1].toLong())
    }

    private fun artDir(c: Context) = File(c.filesDir, "art").apply { mkdirs() }
    fun artFile(c: Context, id: String): File? = if (PHONE_ID.matches(id)) File(artDir(c), "$id.jpg") else null
    private fun notes(c: Context) = c.getSharedPreferences("art", Context.MODE_PRIVATE)

    fun list(c: Context): JSONArray {
        val out = JSONArray()
        val columns = mutableListOf("_id", "title", "artist", "album", "track", "duration", "_display_name", "_size", "date_added", "date_modified", "_data")
        if (Build.VERSION.SDK_INT >= 30) columns += "album_artist"
        val seen = HashSet<String>()
        val known = notes(c)
        c.contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, columns.toTypedArray(),
            "duration >= 30000 AND (is_music != 0 OR mime_type = 'audio/mpeg')", null, "date_added DESC, _id DESC"
        )?.use { q ->
            fun text(name: String): String { val i = q.getColumnIndex(name); return if (i < 0) "" else q.getString(i) ?: "" }
            fun number(name: String): Long { val i = q.getColumnIndex(name); return if (i < 0) 0 else q.getLong(i) }
            while (q.moveToNext()) {
                val path = text("_data")
                if (NOT_MUSIC.containsMatchIn(path)) continue
                val name = text("_display_name").ifEmpty { path.substringAfterLast('/') }
                if (!seen.add(name + "|" + number("_size"))) continue // the same file saved in two folders
                val id = PREFIX + number("_id")
                val version = number("date_modified").toString()
                val title = text("title")
                val album = text("album")
                // Android fills an empty title with the file name, and an empty album with the folder name.
                val folder = path.substringBeforeLast('/', "").substringAfterLast('/')
                val note = known.getString(id, "") ?: ""
                out.put(
                    JSONObject().put("id", id).put("name", name)
                        .put("title", if (title == name.substringBeforeLast('.')) "" else title)
                        .put("who", text("artist")).put("aa", text("album_artist"))
                        .put("alb", if (album == folder) "" else album)
                        .put("no", (number("track") % 1000).toInt()).put("ms", number("duration"))
                        .put("at", number("date_added") * 1000).put("ver", version)
                        .put("art", if (note.startsWith("$version|")) note.substringAfter('|') else "")
                )
            }
        }
        return out
    }

    /** Takes the photo out of each song that hasn't been looked at yet. Calls [found] now and then with id -> colour. */
    fun readArt(c: Context, songs: JSONArray, stop: () -> Boolean, found: (JSONObject) -> Unit) {
        val known = notes(c)
        var batch = JSONObject()
        val ids = HashSet<String>()
        for (i in 0 until songs.length()) {
            if (stop()) return
            val s = songs.getJSONObject(i)
            val id = s.getString("id"); val version = s.getString("ver")
            ids += id
            if ((known.getString(id, "") ?: "").startsWith("$version|")) continue
            val colour = runCatching { saveArt(c, id) }.getOrDefault("")
            known.edit().putString(id, "$version|$colour").apply()
            if (colour.isNotEmpty()) batch.put(id, colour)
            if (batch.length() >= 25) { found(batch); batch = JSONObject() }
        }
        if (batch.length() > 0) found(batch)
        known.all.keys.filter { it !in ids }.forEach { known.edit().remove(it).apply(); artFile(c, it)?.delete() }
    }

    private fun saveArt(c: Context, id: String): String {
        val reader = MediaMetadataRetriever()
        val bytes = try { reader.setDataSource(c, uri(id)); reader.embeddedPicture } finally { reader.release() } ?: return ""
        val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, size)
        var skip = 1
        while (minOf(size.outWidth, size.outHeight) / (skip * 2) >= 640) skip *= 2
        val full = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = skip }) ?: return ""
        val side = minOf(full.width, full.height)
        val square = Bitmap.createBitmap(full, (full.width - side) / 2, (full.height - side) / 2, side, side)
        val small = if (side > 640) Bitmap.createScaledBitmap(square, 640, 640, true) else square
        artFile(c, id)!!.outputStream().use { small.compress(Bitmap.CompressFormat.JPEG, 86, it) }
        var step = small
        while (step.width > 1) step = Bitmap.createScaledBitmap(step, maxOf(1, step.width / 2), maxOf(1, step.height / 2), true)
        val p = step.getPixel(0, 0)
        return "rgb(${p shr 16 and 255},${p shr 8 and 255},${p and 255})"
    }
}
