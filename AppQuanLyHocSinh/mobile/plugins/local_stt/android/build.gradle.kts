plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

android {
    compileSdk = 34
    namespace = "com.example.local_stt"
    defaultConfig {
        minSdk = 21
    }

    compileOptions {
        // Match the app's Java compatibility (use 11 to align with the app module)
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        // Keep Kotlin jvmTarget aligned with Java compile target
        jvmTarget = JavaVersion.VERSION_11.toString()
    }
}

dependencies {
    // no external dependencies
}
