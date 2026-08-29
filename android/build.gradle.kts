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
    project.layout.buildDirectory.value(
        rootProject.layout.buildDirectory
            .dir(project.name)
            .get()
    )

    afterEvaluate {
        extensions.findByName("android")?.let { androidExt ->
            val compileSdkMethod =
                androidExt.javaClass.methods.firstOrNull {
                    it.name == "getCompileSdk"
                }

            if (compileSdkMethod != null) {
                try {
                    val current = compileSdkMethod.invoke(androidExt)
                    if (current is String && current.toIntOrNull() ?: 0 < 36) {
                        androidExt.javaClass.methods
                            .firstOrNull {
                                it.name == "setCompileSdk" &&
                                it.parameterTypes.size == 1
                            }
                            ?.invoke(androidExt, "36")
                    }
                } catch (_: Exception) {
                    // Ignore plugins that do not expose compileSdk this way.
                }
            }
        }
    }
}

subprojects {
    evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
