package org.upshifts.barak

import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.SystemClock
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import com.google.common.util.concurrent.Futures
import com.google.common.util.concurrent.ListenableFuture

/** Plays the music, with the screen off or the app closed, and shows the lock-screen controls. */
@OptIn(UnstableApi::class)
class PlayerService : MediaSessionService() {
    private var session: MediaSession? = null

    override fun onCreate() {
        super.onCreate()
        Offline.start(this)
        val plain = DefaultDataSource.Factory(this)
        val sources = DataSource.Factory { SongSource(plain.createDataSource()) { id, ticket -> if (ticket == null) fromKept.add(id) else { fromKept.remove(id); Heard.opened(id, ticket) } } }
        val player = ExoPlayer.Builder(this)
            .setMediaSourceFactory(DefaultMediaSourceFactory(this).setDataSourceFactory(sources))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MUSIC).build(), true)
            .setHandleAudioBecomingNoisy(true)
            .setWakeMode(C.WAKE_MODE_NETWORK)
            .build()
        player.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                // The list is finished: rest at its first song, ready to play again.
                if (state == Player.STATE_ENDED) { heard(playing); player.pause(); player.seekTo(0, 0) }
            }
            override fun onPlayerError(error: PlaybackException) { heard(player.currentMediaItem?.mediaId); player.pause() }
            // Only time really spent playing is counted.
            override fun onIsPlayingChanged(on: Boolean) {
                val now = SystemClock.elapsedRealtime()
                if (on) { if (listened == 0L && since == 0L) started = System.currentTimeMillis(); since = now }
                else if (since > 0) { listened += now - since; since = 0; playing?.let { if (it in fromKept) Offline.played(it, started, listened, false) } }
            }
            override fun onMediaItemTransition(item: MediaItem?, reason: Int) { heard(playing); playing = item?.mediaId; if (player.isPlaying) { since = SystemClock.elapsedRealtime(); started = System.currentTimeMillis() } }
        })
        val open = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        session = MediaSession.Builder(this, player).setSessionActivity(open).setCallback(object : MediaSession.Callback {
            // Songs arrive by id only. What an id may point to is decided here and nowhere else.
            override fun onAddMediaItems(s: MediaSession, who: MediaSession.ControllerInfo, items: MutableList<MediaItem>): ListenableFuture<MutableList<MediaItem>> =
                Futures.immediateFuture(items.mapNotNull { item -> source(item.mediaId)?.let { item.buildUpon().setUri(it).build() } }.toMutableList())
        }).build()
    }

    private val fromKept = java.util.Collections.newSetFromMap(java.util.concurrent.ConcurrentHashMap<String, Boolean>())
    private var playing: String? = null
    private var started = 0L
    private var since = 0L
    private var listened = 0L
    private fun heard(id: String?) {
        if (since > 0) { listened += SystemClock.elapsedRealtime() - since; since = 0 }
        if (id != null) { if (id in fromKept) Offline.played(id, started, listened, true) else Heard.played(id, listened) }
        listened = 0
        Offline.check()
    }

    private fun source(id: String): Uri? =
        Songs.uri(id) ?: if (Songs.PUBLISHED_ID.matches(id)) Uri.parse("barak://song/$id") else null

    override fun onGetSession(controller: MediaSession.ControllerInfo) = session

    override fun onTaskRemoved(rootIntent: Intent?) {
        val p = session?.player
        if (p == null || !p.playWhenReady || p.mediaItemCount == 0) stopSelf()
    }

    override fun onDestroy() {
        heard(playing); session?.run { player.release(); release() }
        session = null
        super.onDestroy()
    }
}
