import groovy.json.JsonSlurper

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.filefusion.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Needed by flutter_local_notifications
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "io.filefusion.mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // Firebase settings from the old app's file, which is not in git. Without it the app works, but gets no notifications from the server.
        val firebase = rootProject.file("../../android/app/google-services.json")
        if (firebase.exists()) {
            val json = JsonSlurper().parse(firebase) as Map<*, *>
            val project = json["project_info"] as Map<*, *>
            val client = (json["client"] as List<*>).first() as Map<*, *>
            resValue("string", "google_app_id", (client["client_info"] as Map<*, *>)["mobilesdk_app_id"] as String)
            resValue("string", "google_api_key", ((client["api_key"] as List<*>).first() as Map<*, *>)["current_key"] as String)
            resValue("string", "gcm_defaultSenderId", project["project_number"] as String)
            resValue("string", "project_id", project["project_id"] as String)
        }
    }

    // Two apps that can be installed side by side
    flavorDimensions += "server"
    productFlavors {
        create("live") {
            dimension = "server"
            manifestPlaceholders["appName"] = "FileFusion"
        }
        create("local") {
            dimension = "server"
            applicationIdSuffix = ".local"
            manifestPlaceholders["appName"] = "FileFusion Local"
        }
    }

    buildTypes {
        release {
            // Signed with this PC's debug key. Play Store needs a real key.
            signingConfig = signingConfigs.getByName("debug")
            // Code shrinking can silently break the background sync and reminder plugins
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
