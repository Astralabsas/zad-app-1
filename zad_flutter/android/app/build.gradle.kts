plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.aistudio.zad.wrtqvx"
    // Pinned, not flutter.compileSdkVersion: permission_handler_android 13
    // publishes AAR metadata demanding API 37 or later, and the build fails in
    // :app:checkDebugAarMetadata against the Flutter default.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // flutter_local_notifications uses java.time on API levels without it.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.aistudio.zad.wrtqvx"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Play rejected the bundle on 2026-10-24 with «تعذرت الترجمة إلى ar, tr». The
    // owner confirmed on 2026-10-26 that Play's Gemini translation was never on,
    // and decided the bundle ships its own strings for both: values-ar and
    // values-tr hold a hand-written strings.xml each. res/resources.properties says
    // the default strings are Arabic; generateLocaleConfig hands Android 13+ and
    // Play the list; localeFilters keeps exactly these three languages, so tr has
    // to be listed here or its folder is stripped from the bundle (ZAD_PLAN ٠.١).
    androidResources {
        generateLocaleConfig = true
        localeFilters += listOf("ar", "en", "tr")
    }

    // Play upload key, env-var only (never in the repo). Set KEYSTORE_PATH,
    // STORE_PASSWORD, KEY_ALIAS, KEY_PASSWORD for the Play bundle; without them
    // release builds stay debug-signed so the phone APK installs over itself.
    val uploadKeystore = System.getenv("KEYSTORE_PATH")?.takeIf { it.isNotBlank() }
    signingConfigs {
        if (uploadKeystore != null) {
            create("upload") {
                storeFile = file(uploadKeystore)
                storePassword = System.getenv("STORE_PASSWORD")
                keyAlias = System.getenv("KEY_ALIAS")
                keyPassword = System.getenv("KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (uploadKeystore != null) "upload" else "debug")
        }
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

dependencies {
    // The same desugaring library and version the Kotlin app ships.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")

    // Floors for indirect libraries (pulled in by the Flutter plugins, Firebase,
    // Play services and ML Kit) with known advisories (ZAD_REMAINING item 31).
    // constraints{} never adds a dependency: they only lift a transitive version
    // that resolves below the patched one, and are inert when it is already above.
    // Checked against the GitHub advisory database 2026-12-06; the resolved graph
    // itself was NOT inspected (no Gradle build in the container).
    constraints {
        implementation("com.google.protobuf:protobuf-javalite:3.25.5") {
            because("CVE-2024-7254 (GHSA-735f-pc8j-v9w8): unbounded recursion parsing nested groups")
        }
        implementation("com.squareup.okhttp3:okhttp:4.9.2") {
            because("CVE-2021-0341 (GHSA-3cqm-mf7h-prrj): hostname verification")
        }
        implementation("com.google.code.gson:gson:2.8.9") {
            because("CVE-2022-25647 (GHSA-4jrv-ppp4-jm57): deserialization of untrusted data")
        }
        implementation("com.google.guava:guava:33.7.2-android") {
            because("GHSA-xxph-c9ww-hj94: CompactHashMap/Set deserialization memory allocation")
        }
    }
}
