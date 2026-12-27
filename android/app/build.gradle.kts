plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Gradle configures every build type during sync and debug builds. Only the
// wrapper's single APK task or an explicit signing preflight may load keys.
val request = gradle.startParameter
val releaseSigningEnabled =
    providers.environmentVariable("SENDA_SIGN_RELEASE").orNull == "1" &&
        request.taskNames.singleOrNull() in setOf("assembleRelease", ":app:checkReleaseSigning") &&
        !request.isDryRun &&
        request.projectProperties.keys.none { it.startsWith("android.injected.") } &&
        !providers.systemProperty("idea.sync.active").isPresent

val checkReleaseSigning by tasks.registering {
    doLast {
        check(releaseSigningEnabled) {
            "Use scripts/android-build release to sign a Senda release APK."
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" || it.name == "validateSigningRelease" }.configureEach {
    dependsOn(checkReleaseSigning)
}

android {
    namespace = "dev.pranavr.senda"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "dev.pranavr.senda"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Flutter 3.35 defaults to all three ABI filters even for a single AOT target.
    // Match native dependencies to the ARM64 release without splitting the APK.
    if (providers.gradleProperty("target-platform").orNull == "android-arm64") {
        buildTypes.getByName("release").ndk.abiFilters.apply {
            clear()
            add("arm64-v8a")
        }
    }

    if (releaseSigningEnabled) {
        val signingDir = file("${System.getProperty("user.home")}/.config/senda/release")
        val releaseStore = signingDir.resolve("senda.p12")
        val passwordFile = signingDir.resolve("password")
        check(releaseStore.isFile && passwordFile.isFile) {
            "Senda release signing is missing. Restore ~/.config/senda/release or see docs/android-build.md."
        }
        val password = passwordFile.readText().trim()
        check(password.isNotEmpty()) { "The Senda release password file is empty." }
        buildTypes.getByName("release").signingConfig = signingConfigs.create("release") {
            storeFile = releaseStore
            storeType = "PKCS12"
            keyAlias = "senda"
            storePassword = password
            keyPassword = password
        }
    }
}

flutter {
    source = "../.."
}
