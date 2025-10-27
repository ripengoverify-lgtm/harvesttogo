plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.ripengo"
    compileSdk = 36  // Updated to Android 15 (API 36) as required by the dependencies
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        // Enable core library desugaring for use of Java 8+ APIs on older Android versions
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }
    
    // Lint options to suppress warnings
    lint {
        disable.addAll(listOf("Deprecation", "UncheckedCast", "RawUseOfParameterized"))
        abortOnError = false
        warningsAsErrors = false
        quiet = true
    }
    
    // Additional configuration to suppress Java version warnings
    tasks.withType<JavaCompile> {
        options.compilerArgs.addAll(listOf(
            "-Xlint:-options", 
            "-Xlint:-deprecation", 
            "-Xlint:-unchecked",
            "-Xlint:-rawtypes",
            "-Xlint:-serial"
        ))
        sourceCompatibility = "11"
        targetCompatibility = "11"
        
        // Suppress all warnings for external dependencies
        options.compilerArgs.add("-Xlint:none")
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ripengo"
        // You can update the following values to match your application needs.
                // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion  // Android 6.0 (Marshmallow)
        targetSdk = 36  // Updated to Android 15 (API 36)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

dependencies {
    implementation("com.google.android.play:core:1.10.3")
    // Add dependency for Java 8+ API desugaring support
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.3")
}

flutter {
    source = "../.."
}
