import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Khóa tải lên CH Play: chỉ dùng khi build AAB (flutter build appbundle). APK cài tay vẫn ký
// khóa debug như trước, vì đổi chữ ký thì không cài đè được lên app đang có dữ liệu.
// android/key.properties do tao_khoa_chplay.cmd tạo, nằm trong .gitignore.
val uploadKeyFile = rootProject.file("key.properties")
val buildingBundle = gradle.startParameter.taskNames.any {
    it.contains("bundle", ignoreCase = true) && it.contains("release", ignoreCase = true)
}
if (buildingBundle && !uploadKeyFile.exists()) {
    throw GradleException("Chua co android/key.properties. Chay D:\\DevMobile\\tao_khoa_chplay.cmd truoc.")
}

android {
    namespace = "io.github.vawn169.lens_vocab"
    // flutter_local_notifications 23 cần compileSdk 37.
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Bắt buộc với flutter_local_notifications (hẹn giờ trên Android cũ).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "io.github.vawn169.lens_vocab"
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

    // Mô hình .tflite (assets/ml) không nén, theo hướng dẫn google_mlkit_image_labeling.
    androidResources {
        noCompress += "tflite"
    }

    signingConfigs {
        if (buildingBundle) {
            create("upload") {
                val key = Properties().apply { uploadKeyFile.inputStream().use { load(it) } }
                storeFile = file(key.getProperty("storeFile"))
                storePassword = key.getProperty("storePassword")
                keyAlias = key.getProperty("keyAlias")
                keyPassword = key.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (buildingBundle) "upload" else "debug")
        }
        debug {
            // Bản debug / test trên máy thật là một app riêng (…lens_vocab.test), để cài bản
            // test không bao giờ đè hay gỡ app thật và dữ liệu của người dùng (sự cố 14/12/2026).
            applicationIdSuffix = ".test"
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
