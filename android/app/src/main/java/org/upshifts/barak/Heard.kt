package org.upshifts.barak

import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/** Tells Barak's server that a song was listened to online, so its owners can be counted and paid. */
object Heard {
    private const val OLD = 11 * 3_600_000L
    private class Ticket(val text: String, val at: Long)
    private val tickets = HashMap<String, ArrayDeque<Ticket>>()
    private val worker = Executors.newSingleThreadExecutor()

    /** The server gives one with each link. Moving about in a song opens more links, so only a few are kept. */
    @Synchronized fun opened(id: String, ticket: String) {
        if (ticket.isEmpty()) return
        val q = tickets.getOrPut(id) { ArrayDeque() }
        q.addLast(Ticket(ticket, System.currentTimeMillis())); if (q.size > 3) q.removeAt(1)
    }
    @Synchronized private fun take(id: String): String? {
        val q = tickets[id] ?: return null; val now = System.currentTimeMillis()
        while (q.isNotEmpty() && now - q.first().at > OLD) q.removeFirst()
        return q.removeFirstOrNull()?.text.also { if (q.isEmpty()) tickets.remove(id) }
    }
    fun played(id: String, ms: Long) {
        if (ms < 5_000) return
        val body = JSONObject().put("ticket", take(id) ?: return).put("ms", ms).toString().toByteArray()
        worker.execute {
            for (wait in longArrayOf(0, 5_000, 60_000)) {
                Thread.sleep(wait)
                val done = runCatching {
                    val c = URL("https://${BuildConfig.HOST}/heard").openConnection() as HttpURLConnection
                    c.requestMethod = "POST"; c.doOutput = true; c.connectTimeout = 10_000; c.readTimeout = 20_000
                    try { c.outputStream.use { it.write(body) }; c.responseCode < 500 } finally { c.disconnect() }
                }.getOrDefault(false)
                if (done) break
            }
        }
    }
}
