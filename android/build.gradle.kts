import com.android.build.api.variant.LibraryAndroidComponentsExtension
import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import org.jetbrains.kotlin.gradle.tasks.KotlinCompile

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
        // WorkManager assumes AGP 9 enables built-in Kotlin. This app still
        // explicitly disables it, so compile that plugin with the existing KGP.
        if (project.name == "workmanager_android" &&
            providers.gradleProperty("android.builtInKotlin").orNull == "false") {
            pluginManager.apply("org.jetbrains.kotlin.android")
            tasks.withType<KotlinCompile>().configureEach {
                compilerOptions.jvmTarget.set(JvmTarget.JVM_1_8)
            }
        }
        extensions.configure<LibraryAndroidComponentsExtension> {
            finalizeDsl { android ->
                // Plugin libraries must meet their dependencies' compile SDK requirements.
                android.compileSdk = maxOf(android.compileSdk ?: 0, 36)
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
