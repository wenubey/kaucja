import com.github.triplet.gradle.androidpublisher.ReleaseStatus
import java.util.Properties
import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.androidApplication)
    alias(libs.plugins.composeCompiler)
    alias(libs.plugins.playPublisher)
}

// The upload key lives outside the repo; keystore.properties (gitignored) points at it.
// Without that file the release build is left unsigned, so a fresh clone still builds.
val keystorePropertiesFile = rootProject.file("keystore.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) keystorePropertiesFile.inputStream().use(::load)
}

// Release versions come from the git tag: CI passes -PversionName=1.2.3 for tag v1.2.3.
// versionCode is derived from it (1.2.3 → 10203).
val appVersionName: String = providers.gradleProperty("versionName").orNull ?: "1.0.0"
val appVersionCode: Int = appVersionName.let { name ->
    val (major, minor, patch) = requireNotNull(Regex("""(\d+)\.(\d+)\.(\d+)""").matchEntire(name)) {
        "versionName must look like 1.2.3, was '$name'"
    }.destructured.toList().map(String::toInt)
    require(minor < 100 && patch < 100) { "minor and patch must be below 100, was '$name'" }
    major * 10_000 + minor * 100 + patch
}

// JVM 17, like every library module (KmpLibraryConventionPlugin): Kotlin cannot inline their JVM 17
// bytecode into a lower target.
kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_17
    }
}
dependencies {
    implementation(project(":shared"))
    implementation(project(":core:designsystem"))
    testImplementation(libs.kotlin.test.junit)

    implementation(libs.androidx.activity.compose)

    implementation(libs.compose.uiToolingPreview)
    debugImplementation(libs.compose.uiTooling)
}

android {
    namespace = "com.wenubey.dzialomat"
    compileSdk {
        version = release(libs.versions.android.compileSdk.get().toInt()) {
            minorApiLevel = libs.versions.android.compileSdkMinor.get().toInt()
        }
    }

    defaultConfig {
        applicationId = "com.wenubey.dzialomat"
        minSdk = libs.versions.android.minSdk.get().toInt()
        targetSdk = libs.versions.android.targetSdk.get().toInt()
        versionCode = appVersionCode
        versionName = appVersionName
    }
    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }
    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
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
            signingConfig = signingConfigs.findByName("release")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildFeatures {
        compose = true
    }
}

// Gradle Play Publisher. Credentials come from ANDROID_PUBLISHER_CREDENTIALS (a GitHub secret on CI),
// so no key file is referenced from the build. The listing lives in src/main/play.
play {
    track.set("internal")
    defaultToAppBundles.set(true)
    releaseStatus.set(ReleaseStatus.COMPLETED)
}
