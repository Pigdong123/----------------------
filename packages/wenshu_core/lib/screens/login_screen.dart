import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/state/app_scope.dart';
import '../core/state/home_controller.dart';
import '../core/utils/constants.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _serverUrl = TextEditingController();

  bool _registerMode = false;
  bool _loading = false;
  bool _showServer = false;
  String _role = 'STUDENT';
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_serverUrl.text.isEmpty) {
      _serverUrl.text = AppScope.read(context).baseUrl;
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _serverUrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _username.text.trim();
    final password = _password.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = '请输入用户名和密码');
      return;
    }
    if (_registerMode && password.length < 6) {
      setState(() => _error = '密码至少 6 位');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final session = AppScope.read(context);
    try {
      if (_registerMode) {
        await session.register(
          username: username,
          password: password,
          role: _role,
        );
        if (!mounted) return;
        setState(() => _registerMode = false);
        showSnack(context, '注册成功，请登录');
      } else {
        await session.login(username, password);
        if (!mounted) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = '操作失败：$error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveServer() async {
    final url = _serverUrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = '服务器地址不能为空');
      return;
    }
    await AppScope.read(context).updateBaseUrl(url);
    if (!mounted) return;
    setState(() {
      _showServer = false;
      _error = null;
    });
    showSnack(context, '服务器地址已保存');
  }

  Future<void> _goHome() async {
    if (Navigator.of(context).canPop()) {
      HomeController.goHome(context);
      return;
    }
    final session = AppScope.read(context);
    await session.ensureGuest();
    if (!mounted) return;
    if (!session.isLoggedIn) {
      showSnack(context, '暂时无法连接服务器，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.auto_stories, size: 64, color: colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    appName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '校园课程资源格式适配与转换服务',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Card(
                    elevation: 0,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _registerMode ? '注册账号' : '登录',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: _username,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: '用户名',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            obscureText: true,
                            onSubmitted: (_) => _submit(),
                            decoration: const InputDecoration(
                              labelText: '密码',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                          ),
                          if (_registerMode) ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _role,
                              decoration: const InputDecoration(
                                labelText: '角色',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                              items: roleLabels.entries
                                  .where(
                                    (entry) =>
                                        entry.key == 'STUDENT' ||
                                        entry.key == 'TEACHER',
                                  )
                                  .map(
                                    (entry) => DropdownMenuItem(
                                      value: entry.key,
                                      child: Text(entry.value),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value != null) setState(() => _role = value);
                              },
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(color: colorScheme.error),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _loading ? null : _submit,
                            child: _loading
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(_registerMode ? '注册' : '登录'),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _loading
                                ? null
                                : () => setState(() {
                                    _registerMode = !_registerMode;
                                    _error = null;
                                  }),
                            child: Text(
                              _registerMode ? '已有账号？去登录' : '没有账号？去注册',
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => setState(
                              () => _showServer = !_showServer,
                            ),
                            icon: const Icon(Icons.dns_outlined, size: 18),
                            label: const Text('服务器设置'),
                          ),
                          if (_showServer) ...[
                            TextField(
                              controller: _serverUrl,
                              decoration: const InputDecoration(
                                labelText: '服务器地址',
                                hintText: 'http://localhost:8080/api',
                              ),
                            ),
                            const SizedBox(height: 8),
                            OutlinedButton(
                              onPressed: _saveServer,
                              child: const Text('保存地址'),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Android 模拟器请使用 http://10.0.2.2:8080/api；'
                              '真机请填写电脑局域网 IP。',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '首次注册的账号将自动成为系统管理员',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: HomeEntryButton(onTap: _goHome),
            ),
          ),
        ),
      ],
    ),
    );
  }
}
