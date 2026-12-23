import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// 夜间模拟器集成测试（.github/workflows/android-emulator.yml，x86_64 AVD）需要在 debug 包里
// 保留 x86_64 原生库：CI 在 app/android/gradle.properties 追加 `emulatorAbi=x86_64`
// （或命令行 -PemulatorAbi=x86_64）。不设时与历史完全一致 —— 只 arm64-v8a；正式构建脚本
// 从不设它，release 产物仍是单 ABI arm64-v8a。详见 docs/decisions/emulator-testing.md。
val emulatorAbi = (project.findProperty("emulatorAbi") as String?)?.trim()?.takeIf { it.isNotEmpty() }

android {
    namespace = "com.daoban.shiftassistantpro"
    // 37 = flutter_local_notifications 23 要求的最低 compileSdk（flutter.compileSdkVersion
    // 目前是 36，等 Flutter 默认值追上后可以改回去）。
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.daoban.shiftassistantpro"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // 只打包 arm64-v8a 原生库（含第三方插件的 .so），真正实现单 ABI 瘦身。
        // emulatorAbi 打开时把该 ABI 加进过滤（模拟器集成测试用 x86_64）。
        ndk {
            abiFilters += (emulatorAbi ?: "arm64-v8a")
        }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // 正式签名（独立 keystore，见 app/android/key.properties）；缺失时回退 debug 证书便于本机调试。
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            // 资源收缩会把按名字引用的 res/raw/alarm_beep.wav 当"未使用"删掉，必须关掉
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    // 只保留 arm64-v8a 的第三方原生库（Flutter 自身已由 --target-platform 控制），
    // 避免 32 位设备「能安装但运行时找不到 libflutter.so 而崩溃」。
    // emulatorAbi 打开时不再剔除 x86_64（模拟器集成测试要它）。
    packaging {
        jniLibs {
            excludes += if (emulatorAbi != null) {
                listOf("lib/armeabi-v7a/**")
            } else {
                listOf("lib/armeabi-v7a/**", "lib/x86_64/**")
            }
        }
    }

    // 桌面小组件无真机 JVM 渲染测试（Robolectric + Roborazzi，见 docs/decisions/widget.md）。
    // 说明：只在 `:app:testDebugUnitTest` 这类 JVM 单测生效，不动 APK 产物。
    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            all {
                // Robolectric 下载的 android-all 落在仓库内 build 目录，避免写用户目录
                // （Robolectric MavenDependencyResolver 认 `maven.repo.local`）。
                it.systemProperty(
                    "maven.repo.local",
                    layout.buildDirectory.dir("robolectric-m2").get().asFile.absolutePath,
                )
                // Roborazzi：出图落到 build/widget-jvm-shots（CI 作为 artifact 上传）。
                it.systemProperty(
                    "widget.shot.dir",
                    layout.buildDirectory.dir("widget-jvm-shots").get().asFile.absolutePath,
                )
                // 探针/回归出图（不参与断言；守卫断言走纯结构不变量）。
                it.systemProperty("roborazzi.test.record", "true")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// AGP 9 + Flutter：`package*UnitTestForUnitTest` 读 mergeAssets（含 Flutter 资产），
// 但没声明对 Flutter 插件 `copyFlutterAssets*` 的依赖，Gradle 9 的隐式依赖校验会让
// `:app:testDebugUnitTest` 在任务配置阶段直接失败。补显式 dependsOn（不改产物）。
tasks.matching {
    it.name.startsWith("package") && it.name.endsWith("UnitTestForUnitTest")
}.configureEach {
    dependsOn(tasks.matching { it.name.startsWith("copyFlutterAssets") })
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // FileProvider（更新 APK 应用内安装需要）
    implementation("androidx.core:core:1.20.0")

    // 桌面小组件 JVM 渲染测试（仅单测 classpath，不进 APK）：
    // Robolectric 4.18.1（当前最新稳定版；支持 API 24–37 由探针实测）+ Roborazzi 1.82.0。
    testImplementation("junit:junit:4.13.2")
    testImplementation("androidx.test:core:1.7.0")
    testImplementation("org.robolectric:robolectric:4.18.1")
    testImplementation("io.github.takahirom.roborazzi:roborazzi:1.82.0")
}
