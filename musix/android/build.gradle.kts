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
}

subprojects {
    project.evaluationDependsOn(":app")
}

fun Project.configureAndroidSubproject() {
    val androidExt = extensions.findByName("android")
    if (androidExt is com.android.build.gradle.BaseExtension) {
        if (androidExt.namespace == null) {
            androidExt.namespace = group.toString()
        }
        tasks.configureEach {
            if (name.contains("Kotlin", ignoreCase = true)) {
                val javaTaskName = name.replace("Kotlin", "JavaWithJavac")
                val javaTask = tasks.findByName(javaTaskName)
                    as? org.gradle.api.tasks.compile.JavaCompile
                val targetJvm = javaTask?.targetCompatibility
                    ?: androidExt.compileOptions.targetCompatibility.toString()
                try {
                    val getKotlinOptions = javaClass.getMethod("getKotlinOptions")
                    val kotlinOptions = getKotlinOptions.invoke(this)
                    val setJvmTarget =
                        kotlinOptions.javaClass.getMethod("setJvmTarget", String::class.java)
                    setJvmTarget.invoke(kotlinOptions, targetJvm)
                } catch (_: Exception) {
                }
            }
        }
    }
}

subprojects {
    if (state.executed) {
        configureAndroidSubproject()
    } else {
        afterEvaluate { configureAndroidSubproject() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}