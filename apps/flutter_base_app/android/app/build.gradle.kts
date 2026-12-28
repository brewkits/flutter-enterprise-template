import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // Release builds are minified with R8; without this plugin the mapping
    // file is never uploaded and native-side crashes in Crashlytics cannot be
    // read. Dart symbols (--split-debug-info) are uploaded separately by the
    // release workflow.
    id("com.google.firebase.crashlytics")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Load release signing credentials from key.properties (gitignored).
// Copy key.properties.example → key.properties and fill in real values before
// building a release APK/AAB. Without this file the release build will be
// UNSIGNED and cannot be uploaded to the Play Store.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}

android {
    namespace = "com.flutter.base.project"
    // 37, not 36: permission_handler_android 14.1.0 compiles against
    // Manifest.permission.ACCESS_LOCAL_NETWORK, which only exists from
    // android-37 onwards. Flutter aligns plugin compileSdk to the app's, so
    // leaving this at 36 fails that plugin's javac with "cannot find symbol".
    // targetSdk stays at 36 deliberately — raising it changes runtime
    // behaviour and needs its own testing pass.
    compileSdk = 37
    ndkVersion = "28.2.13676358"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                storeFile = keystoreProperties.getProperty("storeFile")?.let { rootProject.file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
            // Without key.properties the block is intentionally left empty.
            // Gradle will produce an unsigned APK (or fail), forcing the developer
            // to set up signing before a Play Store release.
        }
    }

    defaultConfig {
        applicationId = "com.flutter.base.project"
        // 26 (Android 8.0), above Flutter's own default of 24:
        // native_workmanager — which BackgroundSyncScheduler and the headless
        // outbox worker depend on — declares minSdkVersion 26, so the build
        // cannot go lower while that plugin is used. This drops Android 7.0
        // and 7.1.
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                // Fallback: unsigned build for local dev ONLY.
                // Never ship a release signed with the debug key to the Play Store —
                // you will lose the ability to update the app if the debug key rotates.
                null
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }

    flavorDimensions += "default"
    productFlavors {
        create("dev") {
            dimension = "default"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Flutter Base Project")
        }
        create("qc") {
            dimension = "default"
            applicationIdSuffix = ".qc"
            resValue("string", "app_name", "Flutter Base [QC]")
        }
        create("staging") {
            dimension = "default"
            applicationIdSuffix = ".staging"
            resValue("string", "app_name", "Flutter Base [STG]")
        }
        create("production") {
            dimension = "default"
            resValue("string", "app_name", "Flutter Base Project")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.multidex:multidex:2.0.1")

    // firebase
    implementation(platform("com.google.firebase:firebase-bom:34.4.0"))
    implementation("com.google.firebase:firebase-analytics")

    // local notification
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

configurations.all {
    exclude(group = "com.github.scottyab", module = "rootbeer")
}