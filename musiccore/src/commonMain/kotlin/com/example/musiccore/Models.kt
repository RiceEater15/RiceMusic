package com.example.musiccore

/** Swift-facing track model. Keep it a plain data class so Obj-C export is clean. */
data class IosTrack(
    val id: String,
    val title: String,
    val artist: String,
    val album: String?,
    val artworkUrl: String?,
    val durationSeconds: Long?,
)

/** A playable audio stream for one track. `audioUrl` is signed and expires; re-extract on failure. */
data class IosStream(
    val audioUrl: String,
    val headers: Map<String, String>,
    val mimeType: String?,
    val bitrate: Int?,
    val expiresAtEpochMs: Long?,
    val title: String?,
    val author: String?,
)
