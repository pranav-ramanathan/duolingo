import java.net.URI
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.MessageDigest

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

val nanoEnabled = providers.gradleProperty("sendaNano").orNull == "true"

android {
    sourceSets["main"].java.srcDir(if (nanoEnabled) "src/nano/kotlin" else "src/offline/kotlin")
    if (nanoEnabled) sourceSets["release"].manifest.srcFile("src/nano/AndroidManifest.xml")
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
        minSdk = if (nanoEnabled) 26 else flutter.minSdkVersion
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

dependencies {
    if (nanoEnabled) implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("com.alphacephei:vosk-android:0.3.75@aar")
    implementation("net.java.dev.jna:jna:5.18.1@aar")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.7.3")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
}

android.buildTypes.getByName("release").proguardFiles("vosk-rules.pro")
android.androidResources.noCompress.add("zip")

abstract class PrepareSpanishModel : DefaultTask() {
    @get:OutputDirectory abstract val assets: DirectoryProperty
    @get:Internal abstract val cacheDirectory: DirectoryProperty
    @get:Input abstract val offline: Property<Boolean>

    @TaskAction fun prepare() {
        val name = "vosk-model-small-es-0.42.zip"
        val sha256 = "09b239888f633ef2f0b4e09736e3d9936acfd810bc65d53fad45261762c6511f"
        val cached = cacheDirectory.file(name).get().asFile
        val asset = assets.file(name).get().asFile
        fun verified(file: File): Boolean {
            if (!file.isFile) return false
            val digest = MessageDigest.getInstance("SHA-256")
            file.inputStream().buffered().use { input ->
                val buffer = ByteArray(64 * 1024)
                while (true) {
                    val count = input.read(buffer)
                    if (count < 0) break
                    digest.update(buffer, 0, count)
                }
            }
            return digest.digest().joinToString("") { "%02x".format(it) } == sha256
        }
        if (!verified(cached)) {
            check(!offline.get()) { "Offline build requires $cached with SHA-256 $sha256" }
            cached.parentFile.mkdirs()
            val part = File.createTempFile("vosk-", ".part", cached.parentFile)
            try {
                val url = URI("https://alphacephei.com/vosk/models/$name").toURL()
                val connection = url.openConnection()
                connection.connectTimeout = 15_000
                connection.readTimeout = 60_000
                connection.getInputStream().use { input ->
                    part.outputStream().use { output -> input.copyTo(output, 64 * 1024) }
                }
                check(verified(part)) { "Unexpected SHA-256 for $name" }
                Files.move(
                    part.toPath(), cached.toPath(),
                    StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING,
                )
            } finally {
                part.delete()
            }
        }
        if (!verified(asset)) {
            asset.parentFile.mkdirs()
            Files.copy(cached.toPath(), asset.toPath(), StandardCopyOption.REPLACE_EXISTING)
        }
    }
}

val prepareSpanishModel = tasks.register<PrepareSpanishModel>("prepareSpanishModel") {
    // Gradle can delete stale task outputs before a fresh build. Keep the seed separate.
    cacheDirectory.set(rootProject.layout.buildDirectory.dir("speech-model"))
    offline.set(gradle.startParameter.isOffline)
    outputs.upToDateWhen { false } // Recheck even a pre-seeded or restored cache.
}
androidComponents.onVariants { variant ->
    variant.sources.assets?.addGeneratedSourceDirectory(prepareSpanishModel, PrepareSpanishModel::assets)
}

// Only this opt-in JVM check resolves desktop native code. The APK uses the Android AARs.
val recordingRuntime by configurations.creating {
    isCanBeConsumed = false
}
dependencies {
    recordingRuntime("com.alphacephei:vosk:0.3.38@jar")
    recordingRuntime("net.java.dev.jna:jna:5.18.1@jar")
    recordingRuntime("org.jetbrains.kotlinx:kotlinx-coroutines-core-jvm:1.7.3")
    recordingRuntime("org.json:json:20250517")
    recordingRuntime(kotlin("stdlib"))
}
tasks.register<JavaExec>("verifyRecordedSpanish") {
    group = "verification"
    description = "Decode bundled Spanish clips with desktop Vosk and ffmpeg. No microphone or device."
    val main = tasks.named<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>("compileDebugKotlin")
    val tests = tasks.named<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>("compileDebugUnitTestKotlin")
    classpath(
        recordingRuntime,
        main.flatMap { it.destinationDirectory },
        tests.flatMap { it.destinationDirectory },
    )
    mainClass.set("dev.pranavr.senda.RecordedSpanishKt")
    dependsOn(prepareSpanishModel)
    args(prepareSpanishModel.get().assets.get().asFile, file("src/main/assets/voice/es"))
}
