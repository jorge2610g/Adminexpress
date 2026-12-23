plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.expressdelivery.admin"
    compileSdk = 37 // Lo pide flutter_local_notifications.
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.expressdelivery.admin"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // La firma la entrega el workflow oficial por variables; nunca está en este repositorio.
    val keystore = System.getenv("ADMIN_KEYSTORE")
    if (keystore != null) {
        signingConfigs.create("subida") {
            storeFile = file(keystore)
            storePassword = System.getenv("ADMIN_KEYSTORE_PASS")
            keyAlias = System.getenv("ADMIN_KEY_ALIAS")
            keyPassword = System.getenv("ADMIN_KEYSTORE_PASS")
        }
    }
    // Comprime las librerías dentro del APK: la descarga pesa menos de la mitad.
    packaging {
        jniLibs.useLegacyPackaging = true
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("subida")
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("androidx.core:core:1.13.1")
}
