// The Android half of dpip_engine_channels; see ../pubspec.yaml for why it is a
// plugin at all. AGP and Kotlin come from the app build, which is the only build
// this is ever part of.
plugins {
    id("com.android.library")
}

android {
    namespace = "com.exptech.dpip.enginechannels"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        minSdk = 26
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
