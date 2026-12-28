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
    // Set compileSdk for all subprojects (including Flutter plugins)
    afterEvaluate {
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android")
            if (android is com.android.build.gradle.BaseExtension) {
                // 37, not 36: permission_handler_android 14.1.0 references
                // Build.VERSION_CODES.CINNAMON_BUN and
                // Manifest.permission.ACCESS_LOCAL_NETWORK, which first exist
                // in android-37. This block overrides whatever a plugin
                // declares for itself, so pinning 36 here made that plugin
                // fail javac even though its own build file asks for 37.
                android.compileSdkVersion(37)
                if (android.namespace == null) {
                    android.namespace = project.group.toString()
                }
                android.compileOptions {
                    sourceCompatibility = JavaVersion.VERSION_17
                    targetCompatibility = JavaVersion.VERSION_17
                }
            }
        }
        project.tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
            compilerOptions {
                jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
                // languageVersion is deliberately NOT pinned. Forcing
                // KOTLIN_1_8 here made the compiler reject plugin sources
                // written against a newer language version — native_workmanager
                // 1.8.1 fails to compile under it — even though the toolchain
                // is Kotlin 2.2.20. Letting each module use the toolchain
                // default still accepts older plugin sources, since Kotlin is
                // source-compatible downwards.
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
