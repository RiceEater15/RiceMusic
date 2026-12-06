
package com.example.musiccore

import com.metrolist.innertubex.InnerTube
import com.metrolist.innertubex.InnerTubeLogger
import com.metrolist.innertubex.cipher.YouTubeCipherService
import com.metrolist.innertubex.extraction.AudioQuality
import com.metrolist.innertubex.extraction.ContentHints
import com.metrolist.innertubex.extraction.InnerTubeExtractor
import com.metrolist.innertubex.extraction.YtConfigParserImpl
import com.metrolist.innertubex.models.YouTubeClient
import com.metrolist.innertubex.models.response.SearchResponse
import io.ktor.client.call.body
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

class MusicCore {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)

    private val http = createHttpClient()
    private val logger = InnerTubeLogger.NONE
    private val tube = InnerTube(http, logger = logger)
    private val cipher = YouTubeCipherService(http, logger = logger)

    private val extractor = InnerTubeExtractor(
        YtConfigParserImpl(http, tube, logger = logger, cipherService = cipher),
        cipher,
        tube,
        logger = logger,
    )

    fun search(
        query: String,
        callback: (List<IosTrack>) -> Unit,
    ) {
        scope.launch {
            try {
                val response: SearchResponse =
                    tube.search(YouTubeClient.WEB, query = query).body()

                callback(SearchMapper.map(response))
            } catch (e: Exception) {
                e.printStackTrace()
                callback(emptyList())
            }
        }
    }

    fun stream(
        trackId: String,
        callback: (IosStream?) -> Unit,
    ) {
        scope.launch {
            try {
                val hints = ContentHints(wantVideo = false)
                    .withStreamCapabilities(
                        allowHls = true,
                        allowSabr = false,
                        allowBoundedRange = false,
                        allowProgressive = true,
                    )

                val stream = extractor.extract(
                    videoId = trackId,
                    hints = hints,
                    audioQuality = AudioQuality.HIGH,
                )

                if (stream == null) {
                    callback(null)
                    return@launch
                }

                val md = stream.mediaMetadata

                callback(
                    IosStream(
                        audioUrl = stream.audioUrl,
                        headers = stream.headers,
                        mimeType = stream.mimeType,
                        bitrate = stream.bitrate,
                        expiresAtEpochMs = stream.expiresAt?.toEpochMilliseconds(),
                        title = md?.title,
                        author = md?.author,
                    )
                )
            } catch (e: Exception) {
                e.printStackTrace()
                callback(null)
            }
        }
    }

    fun close() {
        scope.launch {
            try {
                cipher.dispose()
            } catch (e: Exception) {
                e.printStackTrace()
            } finally {
                try {
                    tube.close()
                } catch (e: Exception) {
                    e.printStackTrace()
                }

                http.close()
            }
        }
    }
}
