# 文枢 · Flutter Windows 客户端

校园课程资源格式适配与转换服务系统的 Windows 桌面端，窗口标题为 **文枢**，与 Web、Android 三端共用同一套 `lib/` 源码。

## 功能

与 Web/Android 端一致，桌面宽屏下自动切换为左侧 `NavigationRail` 布局：

- 登录/注册、上传转换、任务列表与详情、下载
- 我的文件、通知、反馈
- AI 助手、管理端、运维端（按角色显示）

## 目录

- `lib/`：完整 Flutter 业务源码
- `windows/runner/main.cpp`：窗口标题 `文枢`
- `windows/runner/Runner.rc`：产品名/文件描述 `文枢`（Unicode 资源块）
- 默认 Flutter 应用图标

## 运行前提

1. Windows 10/11
2. Flutter 3.50+
3. **Visual Studio 2022**，勾选「使用 C++ 的桌面开发」工作负载（含 MSVC、Windows SDK、CMake）
4. 启用 Windows **开发人员模式**（Flutter 插件需要符号链接支持）
   - 设置 → 系统 → 开发者选项 → 开发人员模式

`flutter doctor -v` 中 `Visual Studio - develop Windows apps` 必须为通过。

## 启动 / 构建

```powershell
cd windows
flutter pub get
flutter run -d windows
flutter build windows --release
# 产物：build/windows/x64/runner/Release/
```

## 服务器地址

- 默认：`http://localhost:8080/api`
- 可在登录页「服务器设置」或「我的 → 服务器地址」修改
- 也可构建时注入：
  ```powershell
  flutter build windows --dart-define=API_BASE_URL=http://192.168.1.20:8080/api
  ```

## 下载保存

桌面端下载保存到系统「下载」目录（取不到时回退到应用文档目录），保存后调用 `open_filex` 尝试打开。

## 已知限制

- 当前机器未安装 Visual Studio，因此本次仅完成源码、依赖解析与静态分析；安装 VS 2022 C++ 工作负载并开启开发人员模式后即可运行/构建。
- Windows 构建同样建议将项目放在纯英文路径下，以避免非 ASCII 路径带来的工具链兼容问题。
