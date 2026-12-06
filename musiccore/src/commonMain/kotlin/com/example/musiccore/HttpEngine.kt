package com.example.musiccore

import io.ktor.client.HttpClient

/** Platform HTTP engine. Only iOS targets exist in this project. */
internal expect fun createHttpClient(): HttpClient
