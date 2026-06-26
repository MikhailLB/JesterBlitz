allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // ------------------------------------------------------------
    // Force every Android library plugin to compile against the same
    // compileSdk as the app (36+). Some plugins still ship with
    // compileSdk=34, but their transitive deps (e.g.
    // flutter_plugin_android_lifecycle) now demand 36 — the
    // CheckAarMetadata task aborts the build otherwise.
    //
    // CRITICAL: this `afterEvaluate` must be registered BEFORE the
    // `evaluationDependsOn(":app")` block below — otherwise Gradle
    // throws "Cannot run Project.afterEvaluate(Action) when the
    // project is already evaluated."
    // ------------------------------------------------------------
    afterEvaluate {
        extensions
            .findByType(com.android.build.gradle.LibraryExtension::class.java)
            ?.apply {
                if ((compileSdk ?: 0) < 36) {
                    compileSdk = 36
                }
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
