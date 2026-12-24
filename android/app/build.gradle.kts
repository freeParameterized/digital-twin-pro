import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    // Namespace lock: must match google-services.json package_name
    namespace = "com.production.free_inventory_management_system"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // Namespace lock: explicit applicationId for Firebase/Analytics
        // Personal edition (-PdtpHome=true) installs next to the store app:
        // separate id and launcher name. The default is the store app.
        val homeBuild = (project.findProperty("dtpHome") ?: "false").toString() == "true"
        applicationId = if (homeBuild) "com.production.free_inventory_management_system.home" else "com.production.free_inventory_management_system"
        manifestPlaceholders["appLabel"] = if (homeBuild) "Digital Twin Home" else "Digital Twin Storage"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            val keystorePropertiesFile = rootProject.file("key.properties")
            val keystoreProperties = Properties()
            if (keystorePropertiesFile.exists()) {
                keystoreProperties.load(FileInputStream(keystorePropertiesFile))
            }
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { rootProject.file("app/$it") }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] = "Digital Twin Debug"
        }
        release {
            // Signing with the release keys.
            signingConfig = signingConfigs.getByName("release")
            // Native debug symbols for Google Play crash/ANR analysis
            ndk {
                debugSymbolLevel = "FULL"
            }
        }
    }
}

dependencies {
    implementation("com.google.firebase:firebase-analytics:17.4.1")
}

flutter {
    source = "../.."
}

// Zip native debug symbols for Google Play (merged_native_libs path uses custom build dir ../../build)
tasks.register<Zip>("zipNativeDebugSymbols") {
    group = "Build"
    description = "Zips native debug symbols for upload to Google Play"
    from("../../build/app/intermediates/merged_native_libs/release/mergeReleaseNativeLibs/out/lib")
    exclude("armeabi")  // Play Store rejects legacy armeabi
    exclude("mips")
    archiveFileName.set("native-debug-symbols.zip")
    destinationDirectory.set(file("../../build/app/outputs/bundle/release"))
}

tasks.configureEach {
    if (name == "bundleRelease") {
        finalizedBy("zipNativeDebugSymbols")
    }
}
