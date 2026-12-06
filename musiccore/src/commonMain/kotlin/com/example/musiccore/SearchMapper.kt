package com.example.musiccore

import com.metrolist.innertubex.models.response.SearchResponse
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * SearchResponse exposes sectionListRenderer / tabbedSearchResultsRenderer as raw JsonObject,
 * so renderer traversal is manual (same approach as the harness and NewPipe).
 *
 * If search returns empty results after a library/YouTube layout change, inspect the JSON
 * shape here: contents -> tabbedSearchResultsRenderer -> tabs -> tabRenderer -> content ->
 * sectionListRenderer -> contents -> (musicShelfRenderer | itemSectionRenderer).
 */
internal object SearchMapper {
    fun map(response: SearchResponse): List<IosTrack> {
        val out = LinkedHashMap<String, IosTrack>()
        try {
            val root =
                response.contents?.sectionListRenderer
                    ?: firstTabContent(response.contents?.tabbedSearchResultsRenderer)

            root?.arr("contents")?.forEach { section ->
                val so = section as? JsonObject ?: return@forEach

                so.obj("musicShelfRenderer")?.arr("contents")?.forEach { item ->
                    parseMusicResponsiveListItem(item as? JsonObject)?.let { out.putIfAbsent(it.id, it) }
                }

                so.obj("itemSectionRenderer")?.arr("contents")?.forEach { item ->
                    val io = item as? JsonObject
                    parseVideoRenderer(io?.obj("videoRenderer"))?.let { out.putIfAbsent(it.id, it) }
                    parsePlaylistVideoRenderer(io?.obj("playlistVideoRenderer"))
                        ?.let { out.putIfAbsent(it.id, it) }
                }
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
        return out.values.toList()
    }

    private fun firstTabContent(tabbed: JsonObject?): JsonObject? {
        val tabs = tabbed?.arr("tabs") ?: return null
        val tab = tabs.firstOrNull() as? JsonObject ?: return null
        return tab.obj("tabRenderer")?.obj("content")?.obj("sectionListRenderer")
    }

    private fun parseMusicResponsiveListItem(renderer: JsonObject?): IosTrack? {
        if (renderer == null) return null
        val id =
            renderer.obj("playlistItemData")?.str("videoId")
                ?: renderer.obj("overlay")
                    ?.obj("musicItemThumbnailOverlayRenderer")
                    ?.obj("content")
                    ?.obj("musicPlayButtonRenderer")
                    ?.obj("playNavigationEndpoint")
                    ?.obj("watchEndpoint")
                    ?.str("videoId")
                ?: return null
        val flex = renderer.arr("flexColumns") ?: return null
        val title = flex.getOrNull(0)?.let { (it as? JsonObject)?.textOf("musicResponsiveListItemFlexColumnRenderer") }
        val artist = flex.getOrNull(1)?.let { (it as? JsonObject)?.textOf("musicResponsiveListItemFlexColumnRenderer") }
        val album = flex.getOrNull(2)?.let { (it as? JsonObject)?.textOf("musicResponsiveListItemFlexColumnRenderer") }
        val artwork =
            renderer.obj("thumbnail")
                ?.obj("musicThumbnailRenderer")
                ?.obj("thumbnail")
                ?.arr("thumbnails")
                ?.lastOrNull()
                ?.let { (it as? JsonObject)?.str("url") }
        val duration =
            renderer.arr("fixedColumns")
                ?.getOrNull(0)
                ?.let { (it as? JsonObject)?.textOf("musicResponsiveListItemFlexColumnRenderer") }
                ?.let(::parseDuration)
        return IosTrack(
            id = id,
            title = title ?: return null,
            artist = artist ?: "",
            album = album,
            artworkUrl = artwork,
            durationSeconds = duration,
        )
    }

    private fun parseVideoRenderer(renderer: JsonObject?): IosTrack? {
        if (renderer == null) return null
        val id = renderer.str("videoId") ?: return null
        val artwork =
            renderer.obj("thumbnail")
                ?.arr("thumbnails")
                ?.lastOrNull()
                ?.let { (it as? JsonObject)?.str("url") }
        return IosTrack(
            id = id,
            title = renderer.runsText("title") ?: return null,
            artist = renderer.runsText("ownerText") ?: renderer.runsText("longBylineText") ?: "",
            album = null,
            artworkUrl = artwork,
            durationSeconds = renderer.str("lengthText")?.let(::parseDuration)
                ?: renderer.obj("lengthText")?.runsText("runs")?.let(::parseDuration),
        )
    }

    private fun parsePlaylistVideoRenderer(renderer: JsonObject?): IosTrack? {
        if (renderer == null) return null
        val id = renderer.str("videoId") ?: return null
        val artwork =
            renderer.obj("thumbnail")
                ?.arr("thumbnails")
                ?.lastOrNull()
                ?.let { (it as? JsonObject)?.str("url") }
        return IosTrack(
            id = id,
            title = renderer.runsText("title") ?: return null,
            artist = renderer.runsText("longBylineText") ?: renderer.runsText("shortBylineText") ?: "",
            album = null,
            artworkUrl = artwork,
            durationSeconds = renderer.str("lengthText")?.let(::parseDuration),
        )
    }

    private fun parseDuration(text: String): Long? {
        val parts = text.trim().split(":").mapNotNull { it.toLongOrNull() }
        if (parts.isEmpty() || parts.size > 3) return null
        var seconds = 0L
        for (p in parts) seconds = seconds * 60 + p
        return seconds.takeIf { it > 0 }
    }

    private fun JsonObject.textOf(key: String): String? =
        this.obj(key)?.runsText("text") ?: this.obj(key)?.str("simpleText")

    private fun JsonObject.runsText(key: String): String? =
        this.obj(key)
            ?.arr("runs")
            ?.mapNotNull { (it as? JsonObject)?.str("text") }
            ?.joinToString("")
            ?.takeIf { it.isNotBlank() }

    private fun JsonElement?.obj(key: String): JsonObject? = (this as? JsonObject)?.get(key) as? JsonObject

    private fun JsonElement?.arr(key: String): JsonArray? = (this as? JsonObject)?.get(key) as? JsonArray

    private fun JsonElement?.str(key: String): String? =
        ((this as? JsonObject)?.get(key) as? JsonPrimitive)?.takeIf { it.isString }?.content
}
