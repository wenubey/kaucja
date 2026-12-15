plugins {
    alias(libs.plugins.kaucja.kmp.library)
}

kotlin {
    sourceSets {
        commonMain.dependencies {
            api(project(":core:model"))
            implementation(project(":core:network"))
            implementation(project(":core:database"))
        }
    }
}
