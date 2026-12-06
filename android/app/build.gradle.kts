import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Load signing properties after the plugins block.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")

if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use {
        keystoreProperties.load(it)
    }
}

fun requiredSigningProperty(name: String): String {
    return keystoreProperties.getProperty(name)
        ?.takeIf { it.isNotBlank() }
        ?: throw GradleException(
            "Missing or empty '$name' in android/key.properties"
        )
}

val hasReleaseKeystore = keystorePropertiesFile.exists()

if (!hasReleaseKeystore && System.getenv("CI") != null) {
    throw GradleException(
        "android/key.properties missing: release signing secrets not configured"
    )
}

val releaseKeystoreFile = if (hasReleaseKeystore) {
    file(requiredSigningProperty("storeFile"))
} else {
    null
}

if (releaseKeystoreFile != null && !releaseKeystoreFile.isFile) {
    throw GradleException(
        "Upload keystore not found: ${releaseKeystoreFile.absolutePath}"
    )
}


android {
    namespace = "com.rohan.splitmitra"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.rohan.splitmitra"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    
    signingConfigs {
        create("release") {
            if (hasReleaseKeystore) {
                keyAlias = requiredSigningProperty("keyAlias")
                keyPassword = requiredSigningProperty("keyPassword")
                storeFile = releaseKeystoreFile
                storePassword = requiredSigningProperty("storePassword")
            }
        }
    }


    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // CI/Play builds must be signed with the upload key, never the debug key.
            if (!keystorePropertiesFile.exists() && System.getenv("CI") != null) {
                throw GradleException("android/key.properties missing: release signing secrets not configured")
            }
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}
