plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "org.upshifts.barak"
    compileSdk = 36
    defaultConfig {
        // The package id stays the same across the rename, so new versions install over old ones.
        applicationId = "org.upshifts.gospelworld"
        minSdk = 24
        targetSdk = 36
        versionCode = 11
        versionName = "2.5.0"
        buildConfigField("String", "HOST", "\"gospel-world-playback.nnorest08.workers.dev\"")
        buildConfigField("String", "API", "\"https://fhtijxozsodkajlsndov.supabase.co\"")
    }
    buildFeatures { buildConfig = true }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    kotlinOptions { jvmTarget = "17" }
    // A copy of the screens travels inside the app, for a first start without internet.
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("web"))
}

val copyWeb by tasks.registering(Copy::class) {
    from("../../services/listener-web") { include("index.html", "app.js", "icon-512.png") }
    into(layout.buildDirectory.dir("web/web"))
}
tasks.named("preBuild") { dependsOn(copyWeb) }

dependencies {
    implementation("androidx.activity:activity-ktx:1.10.1")
    implementation("androidx.webkit:webkit:1.14.0")
    implementation("androidx.media3:media3-exoplayer:1.8.0")
    implementation("androidx.media3:media3-session:1.8.0")
}
