# 文枢 · Flutter Web 客户端

校园课程资源格式适配与转换服务系统的 Flutter Web 端，与 Android、Windows 三端共用同一套 `lib/` 源码。

## 功能

- 注册 / 登录 / 退出，JWT 会话持久化（SharedPreferences）
- 文件拖拽或点击上传，上传进度、格式推荐、目标格式与参数选择
- 转换任务列表（自动刷新）、详情、取消、重试、下载
- 我的文件、过期时间、删除
- 通知中心、反馈评分、AI 助手（可降级）
- 管理端（用户/模板/统计/审计）与运维端（队列/引擎/存储/清理），按角色显示

## 目录

```
lib/
├── main.dart / app.dart
├── core/
│   ├── api/        Dio 封装、统一 Result 解析、错误映射
│   ├── auth/       会话与 Token 持久化
│   ├── state/      InheritedNotifier 全局作用域
│   ├── theme/      Material 3 主题
│   ├── utils/      常量、格式化、下载、Android 权限
│   └── widgets/    状态徽章、加载/错误/空态、信息行
├── models/         与后端 DTO 对应的模型
├── services/       认证、文件、任务、反馈、通知、AI、管理、运维
└── screens/        登录、上传、任务、详情、文件、我的、通知、AI、管理、运维
```

## 运行前提

- Flutter 3.50+（Dart 3.14+）
- 后端已启动，默认地址 `http://localhost:8080/api`

## 启动 / 构建

```powershell
cd web
flutter pub get
flutter run -d chrome --web-port 5173
# 或使用 Edge
flutter run -d edge --web-port 5173

flutter build web --release
# 产物在 build/web/
```

## 服务器地址

- 默认：`http://localhost:8080/api`
- 可在登录页「服务器设置」或「我的 → 服务器地址」中修改并持久化
- 也可在构建时注入：
  ```powershell
  flutter build web --dart-define=API_BASE_URL=https://your-server/api
  ```

## 部署

`build/web/` 可交给任意静态服务器；若与后端分离部署，需要后端 `WebMvcConfig` 允许前端域名跨域。

## 说明

- Web 下载通过浏览器 Blob 触发。
- 图片/音频/文档选择使用浏览器文件选择器。
- 浏览器端不执行 Android 权限申请逻辑。
