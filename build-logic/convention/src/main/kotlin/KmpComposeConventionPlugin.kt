import com.android.build.api.dsl.KotlinMultiplatformAndroidLibraryTarget
import org.gradle.api.Plugin
import org.gradle.api.Project
import org.gradle.api.plugins.ExtensionAware
import org.gradle.kotlin.dsl.configure
import org.gradle.kotlin.dsl.dependencies
import org.jetbrains.compose.ComposeExtension
import org.jetbrains.compose.resources.ResourcesExtension
import org.jetbrains.kotlin.gradle.dsl.KotlinMultiplatformExtension

/** A library module with Compose Multiplatform UI and its own string/drawable resources. */
class KmpComposeConventionPlugin : Plugin<Project> {
    override fun apply(target: Project) = with(target) {
        pluginManager.apply("kaucja.kmp.library")
        pluginManager.apply("org.jetbrains.compose")
        pluginManager.apply("org.jetbrains.kotlin.plugin.compose")

        extensions.configure<KotlinMultiplatformExtension> {
            (this as ExtensionAware).extensions.configure<KotlinMultiplatformAndroidLibraryTarget>("android") {
                androidResources { enable = true }
            }
            sourceSets.getByName("commonMain").dependencies {
                implementation(libs.library("compose-runtime"))
                implementation(libs.library("compose-foundation"))
                implementation(libs.library("compose-material3"))
                implementation(libs.library("compose-ui"))
                implementation(libs.library("compose-components-resources"))
                implementation(libs.library("compose-uiToolingPreview"))
            }
            sourceSets.getByName("jvmTest").dependencies {
                implementation(libs.library("compose-uiTest"))
            }
        }
        // Each module's generated Res class lives in a predictable package:
        // :feature:points → com.wenubey.dzialomat.feature.points.generated.resources
        (extensions.getByType(ComposeExtension::class.java) as org.gradle.api.plugins.ExtensionAware)
            .extensions.configure<ResourcesExtension>("resources") {
                packageOfResClass = "$kaucjaNamespace.generated.resources"
            }
        dependencies {
            add("androidRuntimeClasspath", libs.library("compose-uiTooling"))
            // Compose UI tests run on the desktop JVM, which needs Skia for the host OS.
            add("jvmTestImplementation", org.jetbrains.compose.ComposePlugin.DesktopDependencies.currentOs)
        }
    }
}
