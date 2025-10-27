allprojects {
    repositories {
        google()
        mavenCentral()
    }
    
    // Configure Java toolchain globally
    plugins.withType<JavaPlugin> {
        extensions.configure<JavaPluginExtension> {
            toolchain {
                languageVersion.set(JavaLanguageVersion.of(11))
            }
        }
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // Force Java 11 for all subprojects - apply early
    plugins.withType<JavaPlugin> {
        configure<JavaPluginExtension> {
            sourceCompatibility = JavaVersion.VERSION_11
            targetCompatibility = JavaVersion.VERSION_11
        }
    }

    // Force Java 11 for all subprojects
    afterEvaluate {
        extensions.findByType<JavaPluginExtension>()?.apply {
            sourceCompatibility = JavaVersion.VERSION_11
            targetCompatibility = JavaVersion.VERSION_11
        }
        
        tasks.withType<JavaCompile> {
            sourceCompatibility = "11"
            targetCompatibility = "11"
            // Suppress obsolete Java version warnings and all other warnings
            options.compilerArgs.addAll(listOf(
                "-Xlint:-options",
                "-Xlint:-deprecation", 
                "-Xlint:-unchecked",
                "-Xlint:-rawtypes",
                "-Xlint:-serial",
                "-nowarn"
            ))
        }
        
        tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile> {
            kotlinOptions {
                jvmTarget = "11"
            }
        }
    }

    extensions.findByType<com.android.build.gradle.BaseExtension>()?.apply {
        ndkVersion = "27.0.12077973"
        // Remove hardcoded NDK path to use default Android SDK location
        compileOptions {
            sourceCompatibility = JavaVersion.VERSION_11
            targetCompatibility = JavaVersion.VERSION_11
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
