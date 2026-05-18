plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.timbre"
    compileSdk = 34

    ndkVersion = "28.2.13676358"

    defaultConfig {
        applicationId = "com.example.timbre"
        minSdk = flutter.minSdkVersion
        targetSdk = 36

        // ✅ VALORES FIJOS (Flutter los sobreescribe en release)
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
        //jvmTarget = "17"
    }
}

dependencies {
    implementation(kotlin("stdlib"))
    implementation("com.google.android.gms:play-services-location:21.0.1")

    // 🔹 REQUIRED for flutter_local_notifications / java.time
   coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
}

flutter {
    source = "../.."
}
