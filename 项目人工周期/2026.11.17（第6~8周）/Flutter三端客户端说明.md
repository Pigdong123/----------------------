# 文枢 · Flutter 三端客户端

本项目在根目录下提供三套完整 Flutter 工程，分别面向 **Web / Android / Windows**，三套工程共用同一套 `lib/` 业务源码（各自独立目录、独立构建），应用名称统一为 **文枢**。

```
小组项目-校园课程资源格式适配与转换服务系统/
├── web/        Flutter Web 工程（含 build/web 产物）
├── android/    Flutter Android 工程（含 app-debug.apk）
├── windows/    Flutter Windows 工程（源码 + 依赖，待 VS 环境）
├── program file/   原有 Spring Boot 后端 + Vue 前端
└── 需求分析文档.docx
```

## 一、已实现功能

| 模块 | 内容 |
| --- | --- |
| 认证 | 注册、登录、退出、JWT 持久化、首个用户自动成为系统管理员 |
| 上传转换 | 文件选择（拖拽/点击）、上传进度、AI 格式推荐、目标格式与参数（MP3 码率 / WebP 质量 / PDF 清晰度）、创建任务 |
| 任务 | 列表自动刷新、状态筛选、详情、取消、重试、下载 |
| 文件 | 我的文件、大小/状态/过期时间、删除（二次确认） |
| 通知 | 列表、未读数量、全部已读 |
| 反馈 | 星级 + 评语提交，任务详情内联 |
| AI | 服务状态、智能客服、异常诊断（后端可降级） |
| 管理端 | 用户与角色、启停、配额；格式模板增删改启停；统计报表；审计日志（按角色显示） |
| 运维端 | 队列、引擎健康、存储空间、手动清理（按角色显示） |
| 平台适配 | 手机底部导航 / 桌面与 Web 左侧 NavigationRail；Android 权限申请；Windows 窗口标题；Web 浏览器下载 |

## 二、目录结构（三端一致）

```
lib/
├── main.dart                 入口，初始化会话
├── app.dart                  MaterialApp、中文本地化、登录态切换
├── core/
│   ├── api/                  Dio 客户端、统一 Result 解析、错误映射
│   ├── auth/                 AppSession（Token/用户信息持久化）
│   ├── state/                AppScope（InheritedNotifier）
│   ├── theme/                Material 3 主题
│   ├── utils/                常量、格式化、下载、Android 权限
│   └── widgets/              状态徽章、加载/错误/空态、信息行
├── models/models.dart        与后端 DTO 对应的模型
├── services/                 auth/file/task/feedback/notification/ai/admin/ops
└── screens/                  登录、上传、任务、详情、文件、我的、通知、AI、管理、运维
```

## 三、服务器地址

| 运行环境 | 默认 API 地址 |
| --- | --- |
| Web | `http://localhost:8080/api` |
| Android 模拟器 | `http://10.0.2.2:8080/api` |
| Windows | `http://localhost:8080/api` |
| Android 真机 | 登录页填写电脑局域网 IP，如 `http://192.168.1.20:8080/api` |

三端均可在登录页「服务器设置」或「我的 → 服务器地址」中修改，并持久化到本地。
也可构建时注入：`--dart-define=API_BASE_URL=https://your-server/api`。

## 四、构建与运行

### Web

```powershell
cd web
flutter pub get
flutter run -d chrome --web-port 5173
flutter build web --release      # 产物 build/web/
```

### Android

```powershell
cd android
flutter pub get
flutter run -d <device>
flutter build apk --debug
# 已有产物：android/build/app/outputs/flutter-apk/app-debug.apk
```

- 应用名：**文枢**（`application-label` 已验证）
- 包名：`com.campus.wenshu.wenshu`，minSdk 24 / targetSdk 36 / compileSdk 37
- 权限：INTERNET、READ/WRITE_EXTERNAL_STORAGE（旧版本）、READ_MEDIA_IMAGES/AUDIO/VIDEO、POST_NOTIFICATIONS
- 运行时通过 `permission_handler` 申请通知/存储/媒体权限；系统 SAF 文件选择始终可用
- Gradle 已配置阿里云/华为云镜像、HTTP 超时、`android.overridePathCheck=true`、关闭增量编译，适配中文路径

### Windows

```powershell
cd windows
flutter pub get
flutter run -d windows
flutter build windows --release
```

前置条件：
1. 安装 **Visual Studio 2022**，勾选「使用 C++ 的桌面开发」（MSVC + Windows SDK）
2. 开启 **开发人员模式**（设置 → 系统 → 开发者选项），Flutter 插件需要符号链接支持

## 五、本次验证结果

| 项目 | 结果 |
| --- | --- |
| 三端 `flutter analyze` | 通过（仅剩第三方弃用提示） |
| 三端 `flutter test` | 通过（2/2） |
| Web `flutter build web --release` | 成功，`web/build/web/` |
| Android `flutter build apk --debug` | 成功，170MB，`android/build/app/outputs/flutter-apk/app-debug.apk` |
| APK 应用名 / 权限 | `application-label: 文枢`，权限项齐全 |
| Windows `flutter build windows` | 未完成：本机缺 Visual Studio 且未开启开发人员模式（源码/依赖/分析已就绪） |

## 六、说明

- 图表功能暂未接入（按需求「图表待定」），管理端/运维端统计以文字与列表展示。
- 三端均使用 Flutter 默认应用图标。
- iOS 未创建目标平台。
- 后端接口契约来自 `program file/server`，统一响应为 `{code,message,data}`，JWT 通过 `Authorization: Bearer` 传递。
- 若 Android 在中文路径下构建仍异常，可将 `android/` 复制到纯英文路径后再构建（本次已在该方式下成功产出 APK）。
