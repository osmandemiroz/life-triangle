import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
    alias(libs.plugins.ksp)
}

/** Release signing, from an untracked `keystore.properties` next to `settings.gradle.kts`. */
val keystore = Properties().apply {
    val file = rootProject.file("keystore.properties")
    if (file.exists()) file.inputStream().use(::load)
}

/** RevenueCat's public Google Play key (`goog_…`). Set `revenueCatGoogleKey` once the Play app exists. */
val revenueCatGoogleKey = providers.gradleProperty("revenueCatGoogleKey").orElse("").get()

android {
    namespace = "com.safezonear"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.yigituzun.safezonear"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0.29"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (keystore.containsKey("storeFile")) {
            create("release") {
                storeFile = rootProject.file(keystore.getProperty("storeFile"))
                storePassword = keystore.getProperty("storePassword")
                keyAlias = keystore.getProperty("keyAlias")
                keyPassword = keystore.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        debug {
            // Debug builds buy from RevenueCat's Test Store, like the iOS app's, so no real money is involved.
            buildConfigField("String", "REVENUECAT_KEY", "\"${revenueCatGoogleKey.ifEmpty { "test_gGbhkQUuoDRadHFZqRAcfLAgOKN" }}\"")
        }
        release {
            // Without a key the app runs normally and the Pro screen says purchases aren't available.
            buildConfigField("String", "REVENUECAT_KEY", "\"$revenueCatGoogleKey\"")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
            signingConfig = signingConfigs.findByName("release")
        }
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    androidResources {
        // Lists the app's languages in Settings › Apps › SafeZone AR › Language.
        generateLocaleConfig = true
    }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            isReturnDefaultValues = true
            all {
                it.maxParallelForks = 2
                it.maxHeapSize = "1536m"
                // -Pscreens keeps a picture of every screen in app/build/screens.
                if (project.hasProperty("screens")) it.systemProperty("screens", "true")
            }
        }
    }

    lint {
        // Languages whose wording is the same for every number only list "other", which Android falls back to.
        disable += "MissingQuantity"
    }

    packaging {
        resources.excludes += "/META-INF/{AL2.0,LGPL2.1}"
    }
}

ksp {
    arg("room.schemaLocation", "$projectDir/schemas")
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation(libs.compose.ui.tooling.preview)
    implementation(libs.compose.foundation)
    implementation(libs.compose.animation)
    implementation(libs.compose.material3)
    implementation(libs.compose.material.icons)
    implementation(libs.activity.compose)
    implementation(libs.core.ktx)
    implementation(libs.core.splashscreen)
    implementation(libs.lifecycle.runtime.compose)
    implementation(libs.room.runtime)
    implementation(libs.room.ktx)
    ksp(libs.room.compiler)
    implementation(libs.serialization.json)
    implementation(libs.coroutines.android)
    implementation(libs.arcore)
    implementation(libs.play.review)
    implementation(libs.revenuecat) {
        // The app never reads the advertising ID.
        exclude(group = "com.google.android.gms", module = "play-services-ads-identifier")
    }

    debugImplementation(libs.compose.ui.tooling)
    debugImplementation(libs.compose.ui.test.manifest)

    testImplementation(platform(libs.compose.bom))
    testImplementation(libs.junit)
    testImplementation(libs.coroutines.test)
    testImplementation(libs.robolectric)
    testImplementation(libs.test.ext.junit)
    testImplementation(libs.compose.ui.test.junit4)

    androidTestImplementation(platform(libs.compose.bom))
    androidTestImplementation(libs.test.ext.junit)
    androidTestImplementation(libs.test.runner)
    androidTestImplementation(libs.compose.ui.test.junit4)
}
