import 'package:material_ui/material_ui.dart';

import '../core/api/api_exception.dart';
import '../core/state/app_scope.dart';
import '../core/utils/json_utils.dart';
import '../core/widgets/common_widgets.dart';
import '../core/widgets/home_app_bar.dart';
import '../services/ai_service.dart';
import 'login_screen.dart';

class AiScreen extends StatefulWidget {
  const AiScreen({super.key});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final _service = AiService();
  final _chatInput = TextEditingController();
  final _errorInput = TextEditingController();

  Map<String, dynamic> _status = {};
  String? _answer;
  String? _diagnosis;
  bool _asking = false;
  bool _diagnosing = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _chatInput.dispose();
    _errorInput.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    try {
      final status = await _service.status();
      if (mounted) setState(() => _status = status);
    } catch (_) {
      // AI 可选，状态加载失败不阻断页面
    }
  }

  Future<void> _ask() async {
    final question = _chatInput.text.trim();
    if (question.isEmpty) return;
    setState(() {
      _asking = true;
      _answer = null;
    });
    try {
      final answer = await _service.chat(question);
      if (mounted) setState(() => _answer = answer);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '提问失败：$error');
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  Future<void> _diagnose() async {
    final message = _errorInput.text.trim();
    if (message.isEmpty) return;
    setState(() {
      _diagnosing = true;
      _diagnosis = null;
    });
    try {
      final result = await _service.diagnose(message);
      if (mounted) setState(() => _diagnosis = result);
    } on ApiException catch (error) {
      if (mounted) showSnack(context, error.message);
    } catch (error) {
      if (mounted) showSnack(context, '诊断失败：$error');
    } finally {
      if (mounted) setState(() => _diagnosing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context);
    if (session.isGuest) {
      return Scaffold(
        appBar: const HomeAppBar(title: 'AI 助手'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 12),
                const Text('登录后可使用 AI 助手（访客可继续使用上传与转换）'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  ),
                  child: const Text('登录 / 注册'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final enabled = asBool(_status['enabled']);
    final provider = asString(_status['provider'], 'rule');
    return Scaffold(
      appBar: const HomeAppBar(title: 'AI 助手'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            title: 'AI 服务状态',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoRow(label: '状态', value: enabled ? '已启用' : '已关闭'),
                InfoRow(label: '提供方', value: provider),
                const SizedBox(height: 6),
                Text(
                  'AI 功能可降级，关闭后不影响上传、转换与下载。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SectionCard(
            title: '智能客服',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _chatInput,
                  decoration: const InputDecoration(
                    labelText: '你的问题',
                    hintText: '例如：为什么任务失败？怎么选格式？',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: _asking ? null : _ask,
                    child: Text(_asking ? '思考中…' : '提问'),
                  ),
                ),
                if (_answer != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_answer!),
                  ),
                ],
              ],
            ),
          ),
          SectionCard(
            title: '异常诊断',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _errorInput,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: '失败信息',
                    hintText: '粘贴后端返回的失败原因',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    onPressed: _diagnosing ? null : _diagnose,
                    child: Text(_diagnosing ? '诊断中…' : '诊断'),
                  ),
                ),
                if (_diagnosis != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(_diagnosis!),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
