plugins {
    kotlin("multiplatform") version "2.4.21"
    kotlin("plugin.serialization") version "2.4.21"
}

kotlin {
    // Keep these in sync with innertubex's published native targets.
    iosArm64()
    iosSimulatorArm64()

    @OptIn(org.jetbrains.kotlin.gradle.ExperimentalKotlinGradlePluginApi::class)
    xcframeworks {
        framework {
            baseName = "MusicCore"
            isStatic = true
        }
    }

    sourceSets {
        commonMain.dependencies {
            // Pin exactly; innertubex is experimental 0.x and YouTube breaks things without notice.
            implementation("com.github.MetrolistGroup.innertubex:innertubex:v0.13.2")

            // Match innertubex's own Ktor version (see its gradle/libs.versions.toml).
            implementation("io.ktor:ktor-client-core:3.6.0")
            implementation("io.ktor:ktor-client-content-negotiation:3.6.0")
            implementation("io.ktor:ktor-serialization-kotlinx-json:3.6.0")
            implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.11.0")
            implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.12.0")
        }
        iosMain.dependencies {
            implementation("io.ktor:ktor-client-darwin:3.6.0")
        }
    }
}
