package org.upshifts.barak

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.ResolvingDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Plays the music, with the screen off or the app closed, and shows the lock-screen controls. */
@OptIn(UnstableApi::class)
class PlayerService : MediaSessionService() {
    private var session: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        val sources = ResolvingDataSource.Factory(DefaultDataSource.Factory(this)) { resolve(it) }
        val player = ExoPlayer.Builder(this)
            .setMediaSourceFactory(DefaultMediaSourceFactory(this).setDataSourceFactory(sources))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()
        player.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                // The list is finished: rest at its first song, ready to play again.
                if (state == Player.STATE_ENDED) { player.pause(); player.seekTo(0, 0) }
            }
            override fun onPlayerError(error: PlaybackException) { player.pause() }
        })
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        session = MediaSession.Builder(this, player).setSessionActivity(open).setCallback(object : MediaSession.Callback {
            // Songs arrive by id only. What an id may point to is decided here and nowhere else.
            override fun onAddMediaItems(s: MediaSession, who: MediaSession.ControllerInfo, items: MutableList<MediaItem>): ListenableFuture<MutableList<MediaItem>> =
                Futures.immediateFuture(items.mapNotNull { item -> source(item.mediaId)?.let { item.buildUpon().setUri(it).build() } }.toMutableList())
        }).build()
    }

    private fun source(id: String): Uri? =
        Songs.uri(id) ?: if (Songs.PUBLISHED_ID.matches(id)) Uri.parse("barak://song/$id") else null

    /** A published song's link lasts five minutes, so it is fetched, with its licence check, each time it is opened. */
    private fun resolve(spec: DataSpec): DataSpec {
        if (spec.uri.scheme != "barak") return spec
        val c = URL("https://${BuildConfig.HOST}/play?song_id=${spec.uri.lastPathSegment}").openConnection() as HttpURLConnection
        c.connectTimeout = 10_000; c.readTimeout = 10_000
        try {
            if (c.responseCode != 200) throw IOException("not available")
            return spec.withUri(Uri.parse(JSONObject(c.inputStream.bufferedReader().readText()).getString("url")))
        } finally { c.disconnect() }
    }

    override fun onGetSession(controller: MediaSession.ControllerInfo) = session

    override fun onTaskRemoved(rootIntent: Intent?) {
        val p = session?.player
        if (p == null || !p.playWhenReady || p.mediaItemCount == 0) stopSelf()
    }

    override fun onDestroy() {
        session?.run { player.release(); release() }
        session = null
        super.onDestroy()
    }
}
