// Smoke tests that talk to a deployed voctoweb through the API client of VoctoTV
// (https://github.com/justjanne/voctotv). Only its plain JVM `api` module is used,
// so no Android SDK is needed.

pluginManagement {
    repositories {
        gradlePluginPortal()
        mavenCentral()
        google()
    }
}

val voctotvDir = file(providers.gradleProperty("voctotvDir").getOrElse("voctotv"))
require(voctotvDir.resolve("api/build.gradle.kts").isFile) {
    "No VoctoTV checkout in $voctotvDir, see the staging section of the voctoweb README"
}

dependencyResolutionManagement {
    repositories {
        mavenCentral()
        google()
    }
    versionCatalogs {
        create("libs") {
            from(files(voctotvDir.resolve("gradle/libs.versions.toml")))
        }
    }
}

rootProject.name = "voctoweb-smoke-tests"

include(":api")
project(":api").projectDir = voctotvDir.resolve("api")
