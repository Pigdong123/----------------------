// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

class AppEnvironment {
  final String browser;
  final String engine;
  final String platform;
  final String userAgent;
  final double viewportWidth;
  final double viewportHeight;
  final double devicePixelRatio;
  final bool isWeb;

  const AppEnvironment({
    required this.browser,
    required this.engine,
    required this.platform,
    required this.userAgent,
    required this.viewportWidth,
    required this.viewportHeight,
    required this.devicePixelRatio,
    required this.isWeb,
  });
}

String _browserFrom(String ua) {
  final value = ua.toLowerCase();
  if (value.contains('edg/')) return 'Edge';
  if (value.contains('firefox/')) return 'Firefox';
  if (value.contains('chrome/') || value.contains('chromium/')) {
    return value.contains('headlesschrome') ? 'Chrome Headless' : 'Chrome';
  }
  if (value.contains('safari/')) return 'Safari';
  return 'Unknown';
}

String _engineFrom(String ua) {
  final value = ua.toLowerCase();
  if (value.contains('firefox/')) return 'Gecko';
  if (value.contains('chrome/') ||
      value.contains('chromium/') ||
      value.contains('edg/')) {
    return 'Blink';
  }
  if (value.contains('safari/')) return 'WebKit';
  return 'Unknown';
}

AppEnvironment loadAppEnvironment({
  required double width,
  required double height,
}) {
  final ua = html.window.navigator.userAgent;
  return AppEnvironment(
    browser: _browserFrom(ua),
    engine: _engineFrom(ua),
    platform: html.window.navigator.platform ?? 'Unknown',
    userAgent: ua,
    viewportWidth: (html.window.innerWidth ?? width.toInt()).toDouble(),
    viewportHeight: (html.window.innerHeight ?? height.toInt()).toDouble(),
    devicePixelRatio: html.window.devicePixelRatio.toDouble(),
    isWeb: true,
  );
}
