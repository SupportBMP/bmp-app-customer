import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services") apply false
}

// FCM (BMP-16): google-services.json comes from the Firebase console and is
// applied only when present, so a checkout without it still builds (push is
// then disabled at runtime instead of failing the build).
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
} else {
    logger.warn("android/app/google-services.json not found: push notifications are disabled in this build.")
}

// Play upload key. android/key.properties and the keystore stay out of version control.
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

// Flutter hands `--dart-define(-from-file)` values to Gradle as the
// `dart-defines` property: comma-separated, each base64 "KEY=value".
val dartDefines: Map<String, String> = (project.findProperty("dart-defines") as String?).orEmpty()
    .split(',')
    .filter { it.isNotBlank() }
    .mapNotNull { d: String ->
        runCatching { Base64.getDecoder().decode(d).toString(Charsets.UTF_8) }.getOrNull()
    }
    .associate { it.substringBefore('=') to it.substringAfter('=', "") }

// Maps SDK key: GOOGLE_MAPS_API_KEY (Gradle property, env var, or prod.json),
// else the GOOGLE_API_KEY from prod.json that Places already uses.
val googleMapsApiKey: String = listOf(
    project.findProperty("GOOGLE_MAPS_API_KEY") as String?,
    System.getenv("GOOGLE_MAPS_API_KEY"),
    dartDefines["GOOGLE_MAPS_API_KEY"],
    dartDefines["GOOGLE_API_KEY"],
).firstOrNull { !it.isNullOrBlank() } ?: ""

android {
    namespace = "com.bookmypooja.bmp_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.bookmypooja.bmp_app"
        // flutter_secure_storage and geolocator need API 23+, firebase_messaging 17 needs 24+.
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["googleMapsApiKey"] = googleMapsApiKey
    }

    signingConfigs {
        if (keystoreProperties.containsKey("storeFile")) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Falls back to the debug key without key.properties, so `flutter run --release` still works.
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

// Release builds must be made with `--dart-define-from-file=env/prod.json`.
// Without it `String.fromEnvironment` compiles to "" and the app ships with
// no Razorpay key: Place Order then silently never opens checkout (that is
// what happened to 1.0.2 (6)).
val requiredReleaseDefines = listOf("RAZORPAY_KEY", "GOOGLE_API_KEY", "SANITY_PROJECT_ID")
gradle.taskGraph.whenReady {
    val isRelease = allTasks.any { it.project == project && it.name.contains("Release") }
    if (!isRelease) return@whenReady
    val missing = requiredReleaseDefines.filter { dartDefines[it].isNullOrBlank() }
    if (missing.isNotEmpty()) {
        throw GradleException(
            "Release build is missing ${missing.joinToString()}. " +
                "Build with: flutter build appbundle --release --dart-define-from-file=env/prod.json",
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
