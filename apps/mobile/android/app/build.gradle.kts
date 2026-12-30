import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val getuiAppId = providers.gradleProperty("STARRY_GETUI_APP_ID")
    .orElse(providers.environmentVariable("STARRY_GETUI_APP_ID"))
    .orElse(providers.provider {
        val local = rootProject.file("local.properties")
        if (!local.exists()) "" else local.inputStream().use { stream ->
            Properties().apply { load(stream) }.getProperty("STARRY_GETUI_APP_ID", "")
        }
    }).get().trim()
fun pushProperty(name: String): String = providers.gradleProperty(name)
    .orElse(providers.environmentVariable(name))
    .getOrElse("")

val signingFile = file(providers.environmentVariable("STARRY_SIGNING_FILE")
    .getOrElse("D:/Starry-Keys/key.properties"))
val releaseKeys = Properties().apply {
    if (signingFile.isFile) signingFile.inputStream().use { load(it) }
}
val signingReady = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !releaseKeys.getProperty(it).isNullOrBlank() }

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    if (!signingReady) doFirst {
        throw GradleException("Missing release signing settings. Set STARRY_SIGNING_FILE to a complete key.properties file.")
    }
}

android {
    namespace = "cloud.agentchat.starry"
    compileSdk = flutter.compileSdkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        val previewBuild = providers.environmentVariable("STARRY_PREVIEW").getOrElse("false") == "true"
        applicationId = if (previewBuild) "cloud.agentchat.starry.preview" else "cloud.agentchat.starry"
        manifestPlaceholders["appDisplayName"] = if (previewBuild) "星语 预览" else "星语"
        manifestPlaceholders["allowCleartextTraffic"] =
            providers.environmentVariable("STARRY_ALLOW_CLEARTEXT").getOrElse("false")
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        // Pub requires three version components; Android displays the release as 1.0.
        versionName = flutter.versionName.let { if (it == "1.0.0") "1.0" else it }
        manifestPlaceholders["GETUI_APPID"] = getuiAppId.ifBlank { "not-configured" }
        manifestPlaceholders["XIAOMI_APP_ID"] = pushProperty("STARRY_XIAOMI_APP_ID")
        manifestPlaceholders["XIAOMI_APP_KEY"] = pushProperty("STARRY_XIAOMI_APP_KEY")
        manifestPlaceholders["OPPO_APP_KEY"] = pushProperty("STARRY_OPPO_APP_KEY")
        manifestPlaceholders["OPPO_APP_SECRET"] = pushProperty("STARRY_OPPO_APP_SECRET")
        manifestPlaceholders["VIVO_APP_ID"] = pushProperty("STARRY_VIVO_APP_ID")
        manifestPlaceholders["VIVO_APP_KEY"] = pushProperty("STARRY_VIVO_APP_KEY")
        buildConfigField("boolean", "GETUI_CONFIGURED", getuiAppId.isNotBlank().toString())
        val amapKey = pushProperty("STARRY_AMAP_ANDROID_KEY")
        manifestPlaceholders["AMAP_ANDROID_KEY"] = amapKey
        buildConfigField("boolean", "AMAP_CONFIGURED", amapKey.isNotBlank().toString())
        buildConfigField("String", "AMAP_JS_KEY", "\"${pushProperty("STARRY_AMAP_JS_KEY")}\"")
        buildConfigField("String", "AMAP_JS_SECURITY_CODE", "\"${pushProperty("STARRY_AMAP_JS_SECURITY_CODE")}\"")
        buildConfigField("String", "AMAP_JS_PROXY", "\"${pushProperty("STARRY_AMAP_JS_PROXY")}\"")
    }

    buildFeatures {
        buildConfig = true
    }

    signingConfigs {
        create("release") {
            if (signingReady) {
                storeType = "JKS"
                storeFile = signingFile.parentFile.resolve(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            manifestPlaceholders["allowCleartextTraffic"] = "true"
        }
        release {
            buildConfigField("String", "AMAP_JS_SECURITY_CODE", "\"\"")
            signingConfig = signingConfigs.getByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
    implementation("androidx.core:core-splashscreen:1.0.1")
    implementation("androidx.security:security-crypto:1.1.0-alpha06")
    implementation("com.getui:gtsdk:3.3.12.0")
    implementation("com.getui:gtc:3.2.18.0")
    implementation("com.getui.opt:xmp:3.3.7")
    implementation("com.assist-v3:oppo:3.6.0")
    implementation("com.assist-v3:vivo:3.2.0")
}
