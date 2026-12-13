import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Push notifications need the Firebase project's google-services.json in the
// flavor's folder (src/prod, package com.tclinformatix.nexora; src/staging,
// package com.tclinformatix.nexora.staging). A flavor without one still builds
// and runs, with push switched off.
val flavorsWithFirebase = listOf("prod", "staging")
    .filter { file("src/$it/google-services.json").exists() }
if (flavorsWithFirebase.isNotEmpty()) {
    apply(plugin = "com.google.gms.google-services")
    tasks.matching { it.name.startsWith("process") && it.name.endsWith("GoogleServices") }
        .configureEach {
            enabled = flavorsWithFirebase.any { name.contains(it, ignoreCase = true) }
        }
}

android {
    namespace = "com.tclinformatix.nexora"
//    compileSdk = flutter.compileSdkVersion
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(JvmTarget.JVM_17)
            javaParameters.set(true)
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.tclinformatix.nexora"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Instrumentation tests only (patrol_test/); the app's own builds are
        // unaffected. Each test runs on a freshly cleared app.
        testInstrumentationRunner = "pl.leancode.patrol.PatrolJUnitRunner"
        testInstrumentationRunnerArguments["clearPackageData"] = "true"
    }

    // Staging installs next to production: its own id, name and icon. Which
    // servers a build talks to comes from its config/*.json, not from here.
    flavorDimensions += "environment"
    productFlavors {
        create("prod") {
            dimension = "environment"
            isDefault = true
            manifestPlaceholders["appLabel"] = "NEXORA"
        }
        create("staging") {
            dimension = "environment"
            applicationIdSuffix = ".staging"
            manifestPlaceholders["appLabel"] = "NEXORA Staging"
        }
    }

    testOptions {
        execution = "ANDROIDX_TEST_ORCHESTRATOR"
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties.getProperty("keyAlias")
            keyPassword = keystoreProperties.getProperty("keyPassword")
            storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
            storePassword = keystoreProperties.getProperty("storePassword")
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    androidTestUtil("androidx.test:orchestrator:1.5.1")
    // Google Play in-app updates (AppUpdateChannel.kt).
    implementation("com.google.android.play:app-update:2.1.0")
}

