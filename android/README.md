# 文枢 · Flutter Android 客户端

校园课程资源格式适配与转换服务系统的 Android 端，应用显示名为 **文枢**，与 Web、Windows 三端共用同一套 `lib/` 源码。

## 功能

与 Web 端一致：登录/注册、上传转换、任务状态与下载、文件管理、通知、反馈、AI、管理端、运维端。

## 目录

- `lib/`：完整 Flutter 业务源码（与 Web 端相同）
- `android/app/src/main/AndroidManifest.xml`：网络、存储、媒体、通知权限，`android:label="文枢"`，开发期明文 HTTP
- `android/app/build.gradle.kts`：`compileSdk = 37`、`minSdk = 24`
- `android/gradle.properties`：中文路径兼容、关闭增量编译、国内镜像与超时

## 权限说明

已在 `AndroidManifest.xml` 声明：

- `INTERNET`
- `READ_EXTERNAL_STORAGE`（≤ Android 12）
- `WRITE_EXTERNAL_STORAGE`（≤ Android 9）
- `READ_MEDIA_IMAGES` / `READ_MEDIA_AUDIO` / `READ_MEDIA_VIDEO`（Android 13+）
- `POST_NOTIFICATIONS`（Android 13+）

运行时在应用启动与选择文件前通过 `permission_handler` 申请通知、存储与媒体权限；即使拒绝，系统 SAF 文件选择仍可用。

## 服务器地址

- Android 模拟器默认：`http://10.0.2.2:8080/api`
- 真机：在登录页「服务器设置」填写电脑局域网 IP，例如 `http://192.168.1.20:8080/api`，并确保手机与电脑同一 Wi-Fi、防火墙放行 8080
- 也可构建时注入：
  ```powershell
  flutter build apk --dart-define=API_BASE_URL=http://192.168.1.20:8080/api
  ```

## 环境要求

- Flutter 3.50+
- JDK 17
- Android SDK Platform 37.0（包名 `platforms;android-37.0`）、Build-Tools 36、Platform-Tools、NDK 28.2.13676358、CMake 3.22.1
- 本机已配置 `ANDROID_HOME` 与 `flutter config --android-sdk`
- 本项目 Gradle 已配置阿里云/华为云镜像，避免 `maven.google.com` 连接超时

依赖安装参考：

```powershell
sdkmanager "platforms;android-37.0" "build-tools;36.0.0" "ndk;28.2.13676358" "cmake;3.22.1"
```

## 构建

```powershell
cd android
flutter pub get
flutter analyze
flutter build apk --debug
# 产物：build/app/outputs/flutter-apk/app-debug.apk
```

正式包：

```powershell
flutter build apk --release
```

## 中文路径说明

Gradle / Kotlin 对非 ASCII 路径兼容性较差。本项目的 `android/gradle.properties` 已加入 `android.overridePathCheck=true`、`kotlin.incremental=false`、`org.gradle.daemon=false`。若仍构建失败，可将整个 `android/` 目录复制到纯英文路径（例如 `C:\wenshu_android_build`）后再执行 `flutter build apk`。
