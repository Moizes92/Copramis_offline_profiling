import com.android.build.api.variant.LibraryAndroidComponentsExtension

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

    plugins.withId("com.android.library") {
        extensions.configure<LibraryAndroidComponentsExtension> {
            finalizeDsl { android ->
                // Plugin libraries must meet their dependencies' compile SDK requirements.
                android.compileSdk = maxOf(android.compileSdk ?: 0, 36)
                // These Java-only plugins still default to Java 8, which JDK 21
                // warns is obsolete. Android's toolchain supports Java 11 here.
                if (project.name in setOf("flutter_secure_storage", "geolocator_android")) {
                    android.compileOptions.sourceCompatibility = JavaVersion.VERSION_11
                    android.compileOptions.targetCompatibility = JavaVersion.VERSION_11
                }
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
