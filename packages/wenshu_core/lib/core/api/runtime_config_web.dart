import 'dart:js_interop';

@JS('API_BASE_URL')
external JSAny? get _windowApiBaseUrl;

String? runtimeApiBaseUrl() {
  final raw = _windowApiBaseUrl;
  if (raw == null || raw.isUndefinedOrNull) return null;
  final text = (raw as JSString).toDart.trim();
  return text.isEmpty ? null : text;
}