buildscript {
    val kotlinVersion = "1.9.10"
    repositories {
        google()
        mavenCentral()
    }

    dependencies {
        classpath("com.android.tools.build:gradle:8.1.2")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlinVersion")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

subprojects {
    // stripe_android declares a compileOnly dependency on
    // com.stripe:stripe-android-issuing-push-provisioning, which transitively requires
    // com.google.android.gms:play-services-tapandpay. That artifact is not published on
    // public Google Maven, so lint's classpath resolution (lintVitalAnalyzeRelease) fails
    // the release build. It is compileOnly, so it never ships in the AAB; skip lint for
    // this module only instead of changing the app's dependencies.
    if (name == "stripe_android") {
        tasks.matching { it.name.startsWith("lint", ignoreCase = true) }
            .configureEach { enabled = false }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
