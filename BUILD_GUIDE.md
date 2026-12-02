# 打包与运行指南（Android / iOS）

本项目为纯 Flutter 工程，无后端、无代码生成步骤。以下命令默认在项目根目录
（`D:\学习乐园`）执行。

---

## 1. 环境要求

| 组件 | 版本 | 说明 |
|---|---|---|
| Flutter | 3.50.1（stable） | Dart 3.14 |
| JDK | 17（Temurin 17.0.21+） | AGP 9.x 要求 JDK 17，JDK 8 无法构建 |
| Android SDK | Platform 36 / Build-Tools 36 / Platform-Tools | compileSdk = 36 |
| Android NDK | 28.2.13676358 | 首次构建时 AGP 会自动下载 |
| macOS（仅 iOS） | Xcode 15+ / CocoaPods | iOS 15.0+（Flutter 3.50 最低部署目标）；Windows 无法构建 iOS |

本机已安装并可供复用的路径：

```text
Flutter      D:\dev\flutter\bin
JDK 17       D:\dev\android-setup\jdk-17.0.21.1+2
Android SDK  D:\dev\android-sdk
```

Flutter 已绑定这两个路径：

```bash
flutter config --android-sdk="D:\dev\android-sdk" \
               --jdk-dir="D:\dev\android-setup\jdk-17.0.21.1+2"
```

检查环境：

```bash
flutter doctor -v
```

---

## 2. 运行调试

```bash
flutter pub get
flutter devices          # 确认手机 / 模拟器已连接
flutter run
```

连接 Android 手机：打开开发者模式与 USB 调试，`adb devices` 能看到设备即可。

---

## 3. Android APK

### 3.1 一键构建（推荐）

```bash
powershell -ExecutionPolicy Bypass -File tools\build_apk.ps1
```

脚本会：

1. 把源码复制到 `D:\dev\english_paradise_build`（纯英文路径）；
2. 执行 `flutter pub get` / `flutter build apk --release`；
3. 把成品复制到 `release/english-paradise-v1.1.7.apk`。

产物：

```text
release/english-paradise-v1.1.7.apk
```

按 CPU 架构拆分（体积更小，可在英文构建目录中执行）：

```bash
flutter build apk --release --split-per-abi
```

产物为 `app-armeabi-v7a-release.apk`、`app-arm64-v8a-release.apk`、`app-x86_64-release.apk`。
国内主流手机装 **arm64-v8a** 即可。

安装到手机：

```bash
adb install -r release/english-paradise-v1.1.7.apk
```

### 3.2 中文路径 / Kotlin / Lint 兼容（重要）

本项目位于 `D:\学习乐园`。实测直接构建会依次遇到：

| 问题 | 处理 |
|---|---|
| AGP 拒绝非 ASCII 路径 | `android.overridePathCheck=true`（已写入，仅能绕过配置检查） |
| Kotlin 2.4 在中文路径 / Windows 下无法关闭增量缓存 | 构建目录改为纯英文；`kotlin.incremental=false` |
| AGP 9.3 的 lint 使用 Java 21 API（`List.removeLast()`），JDK 17 下崩溃 | 跳过 `lintVital` 任务（Dart 侧已单独 `flutter analyze`） |

因此：

- `android/gradle.properties` 已包含：

```properties
android.overridePathCheck=true
kotlin.incremental=false
kotlin.compiler.execution.strategy=in-process
```

- `android/build.gradle.kts` 已禁用 `lintVital*` 任务：

```kotlin
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) {
            enabled = false
        }
    }
}
```

- **最稳妥的方式仍是把项目放到纯英文路径**（如 `D:\dev\english_paradise`）再直接构建；
  如果要在 JDK 17 下保留 lint 检查，升级到 JDK 21 也可以修复该 lint 崩溃。

> 目录联接（junction）不可行：Gradle 会把路径解析回中文真实路径，Kotlin 仍会失败。
> 必须使用真实英文路径（脚本采用复制方式）。

### 3.3 正式签名（上架 / 长期分发）

V1 默认使用 debug 签名（可直接安装测试）。正式分发请生成自己的 keystore：

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
        -validity 10000 -alias upload
```

在 `android/key.properties` 写入（不要提交到 git）：

```properties
storePassword=你的密码
keyPassword=你的密码
keyAlias=upload
storeFile=../upload-keystore.jks
```

修改 `android/app/build.gradle.kts`：

```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    // ...
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}
```

### 3.4 国内网络加速

Gradle 依赖已优先配置阿里云镜像（`android/settings.gradle.kts`、
`android/build.gradle.kts`），海外环境会自动回落到 google / mavenCentral。
如果 Flutter *SDK 自身* 的 Gradle 插件构建仍慢，可编辑：

```text
<flutter-sdk>/packages/flutter_tools/gradle/settings.gradle.kts
```

在 `repositories` 最前面加入：

```kotlin
maven { url = uri("https://maven.aliyun.com/repository/google") }
maven { url = uri("https://maven.aliyun.com/repository/public") }
```

---

## 4. iOS IPA（需 macOS）

1. 在 Mac 上安装 Flutter 3.50+、Xcode 15+、CocoaPods。
2. 拉取本工程后：

```bash
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace
```

3. 在 Xcode → Runner → Signing & Capabilities 中选择自己的 Team，
   把 Bundle Identifier 改成唯一值（默认 `com.englishparadise.englishParadise`）。
4. 构建：

```bash
flutter build ipa --release
# 产物：build/ios/ipa/*.ipa
```

或使用 Xcode 菜单 **Product → Archive** 导出。

### 已配置的 iOS 项

- `NSMicrophoneUsageDescription`：跟读录音权限说明
- `NSAppTransportSecurity → NSAllowsArbitraryLoadsInWebContent`：允许 WebView 加载 B 站内容
- `UIUserInterfaceStyle = Light`、竖屏主体 + 播放页横屏、状态栏深色图标
- `Info.plist` 显示名：英语幼儿乐园
- AppIcon 全尺寸图标、LaunchImage 启动图

`permission_handler` 如需精简 iOS 权限，可在 `ios/Podfile` 的 `post_install` 中加入
`PERMISSION_MICROPHONE=1` 宏（不配置时默认包含全部权限，不影响功能，但上架审核可能询问用途）。

---

## 5. 内容更新

1. 编辑 `assets/data/content_manifest.json`（格式见 README 第 4 节）。
   学龄前内容用 `stages: ["enlightenment"] / ["kindergarten"]`，小学内容用 `grades: [1..5]`，两者可同时填写。
2. 重新打包即可，无需改 Dart 代码。

也提供了辅助脚本：

```bash
python tools/build_manifest.py      # 按策划表 + B 站接口重新生成清单
python tools/fetch_bilibili_seed.py # 抓取候选视频草稿
python tools/make_icons.py          # 重新生成双端图标 / 启动图
```

> `tools/` 只在本机开发时使用，不参与 App 打包。

---

## 6. 自检与常见问题

### 6.1 已执行的检查

```bash
flutter analyze
# → No issues found!

dart run tools/verify_logic.dart
# → 49 通过, 0 失败
#    包含真实请求 https://b23.tv/TNBe0K7 → BV18S421A7Hx
```

### 6.2 `flutter test` 在本机异常

本机 Flutter 3.50.1 的 `flutter test`（无论是 flutter_tester 还是
`--platform chrome`）在启动测试宿主时都会异常退出（编译器本身手动调用正常）。
这与项目业务代码无关；`test/` 下的单元测试保留完整，可在正常 Flutter 环境运行：

```bash
flutter test
```

临时替代：`dart run tools/verify_logic.dart`（纯 Dart，不依赖 flutter_tester）。

### 6.3 播放器黑屏 / 提示「请用 App 打开」

- 确认设备网络正常，播放页加载的是 `player.bilibili.com` 官方播放器；
- 个别 UP 主关闭外站嵌入属于 B 站策略限制；当前版本已按需求移除跳转 B 站/浏览器入口，仅保留重试；
- 已配置桌面 UA、JS 无限制、iOS 行内播放、Android 免手势初始化。

### 6.4 Gradle 报 `NDK not configured`

`android/app/build.gradle.kts` 使用 `ndkVersion = flutter.ndkVersion`（28.2.13676358）。
首次构建时 AGP 会自动下载；也可手动安装：

```bash
sdkmanager --sdk_root=D:\dev\android-sdk "ndk;28.2.13676358"
```

### 6.5 麦克风权限

- Android：`RECORD_AUDIO` 已写入 `AndroidManifest.xml`；
- iOS：`NSMicrophoneUsageDescription` 已写入 `Info.plist`；
- 用户拒绝后，亲子页会引导去系统设置开启。

### 6.6 构建缓存异常

```bash
flutter clean
flutter pub get
flutter build apk --release
```

若只是 Gradle 依赖缓存异常，可先 `cd android && .\gradlew.bat --stop` 再重试。

---

## 7. 本机构建记录（2026-11-30 ~ 12-01）

| 步骤 | 结果 |
|---|---|
| `flutter pub get` | ✅ 依赖解析成功（record 6.2.1，清单 39 条内容 / 7 个阶段） |
| `flutter analyze` | ✅ No issues found |
| 逻辑自检 49 项 | ✅ 全部通过（含 7 个阶段覆盖与真实短链 `b23.tv/TNBe0K7 → BV18S421A7Hx`） |
| `flutter build apk --release` | ✅ 成功（ASCII 路径 + Kotlin 增量关闭 + 跳过 lintVital） |
| 频道列表空白修复 | ✅ v1.1.2 修复 ContentCard 在无界高度下使用 stretch 的布局错误 |
| 播放页优化 | ✅ v1.1.3 关闭弹幕、默认横屏全屏、移除 B 站跳转 |
| 播放手势 / 选集 | ✅ v1.1.4 单击不暂停、双击暂停；多集内容支持选集 |
| 新增内容 | ✅ v1.1.5 各模块「新增」按钮，粘贴 B 站链接自动拉取并写入 SQLite（DB v2 自动迁移） |
| 删除内容 | ✅ v1.1.6 各模块「删除」按钮，勾选/全选已添加视频并批量删除 |
| 隐藏 / 恢复内置内容 | ✅ v1.1.7 管理面板分「我添加的视频 / 内置内容 / 已隐藏」三段：内置内容可隐藏，支持单条或一键恢复（DB v3 自动迁移，隐藏只在本机生效） |

产物：

```text
release/english-paradise-v1.1.7.apk        54.1 MB
SHA-256: 7837eaae230985b31281eb4f7f2a4c56f8aab680a9965c2e1be881f2701b40bc
```

`aapt2 dump badging` 校验：

```text
package: com.englishparadise.english_paradise
versionName: 1.1.7 (versionCode 9)
minSdkVersion: 26      targetSdkVersion: 36
application-label: 英语幼儿乐园
permissions: INTERNET, RECORD_AUDIO, ACCESS_NETWORK_STATE
native-code: arm64-v8a, armeabi-v7a, x86_64
```

`apksigner verify`：签名有效（当前为 Android Debug 证书，安装测试可用）。

> 本机未连接 Android 设备，且系统未启用模拟器硬件加速，
> 因此尚未做真机运行验收；安装后请按 PRD 第 11 节逐项验证。

---

## 8. 隐私与合规提醒

- App 不采集个人信息、不请求通讯录/相册/定位权限；
- 录音仅保存到 App 私有目录，卸载即删除；
- 视频内容来自 B 站公开链接，版权归原作者；商用请替换为自有或已授权内容。
