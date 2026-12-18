import java.util.Properties
import java.io.FileInputStream

val toolsDir = listOf(
    File(System.getenv("HOME") ?: "", "workspace/tools"),
    File("/home/hatch/workspace/tools"),
    File(System.getProperty("user.home"), "workspace/tools")
).firstOrNull { File(it, "canadadays-signing.properties").exists() }
val signingProps = Properties()
val hasStableKey = toolsDir != null
if (hasStableKey) {
    signingProps.load(FileInputStream(File(toolsDir, "canadadays-signing.properties")))
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "ca.canadadays.canadadays"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }


    signingConfigs {
        if (hasStableKey) {
            create("stable") {
                storeFile = File(toolsDir, signingProps.getProperty("storeFile"))
                storePassword = signingProps.getProperty("storePassword")
                keyAlias = signingProps.getProperty("keyAlias")
                keyPassword = signingProps.getProperty("keyPassword")
            }
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "ca.canadadays.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

buildTypes {
        debug {
            if (hasStableKey) { signingConfig = signingConfigs.getByName("stable") }
        }
        release {
            signingConfig = if (hasStableKey) signingConfigs.getByName("stable") else signingConfigs.getByName("debug")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

flutter {
    source = "../.."
}
