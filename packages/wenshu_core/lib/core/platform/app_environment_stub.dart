import 'package:flutter/foundation.dart';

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

AppEnvironment loadAppEnvironment({
  required double width,
  required double height,
}) {
  return AppEnvironment(
    browser: '非 Web',
    engine: 'Flutter ${defaultTargetPlatform.name}',
    platform: defaultTargetPlatform.name,
    userAgent: defaultTargetPlatform.name,
    viewportWidth: width,
    viewportHeight: height,
    devicePixelRatio: 1,
    isWeb: false,
  );
}
