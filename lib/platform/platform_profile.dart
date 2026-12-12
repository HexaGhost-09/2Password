import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

enum AppPlatform { android, ios, windows, macos, linux, web, fuchsia }

enum AppFormFactor { compact, medium, expanded }

enum NavigationStyle { bottomBar, nativeStack, sidebar }

/// Platform and window classification for adaptive screen composition.
/// Keep vault, encryption, and business logic independent of this class.
@immutable
class PlatformProfile {
  const PlatformProfile({
    required this.platform,
    required this.formFactor,
    required this.width,
  });

  final AppPlatform platform;
  final AppFormFactor formFactor;
  final double width;

  bool get isApple =>
      platform == AppPlatform.ios || platform == AppPlatform.macos;

  bool get isDesktop =>
      platform == AppPlatform.windows ||
      platform == AppPlatform.macos ||
      platform == AppPlatform.linux;

  bool get isMobile =>
      platform == AppPlatform.android || platform == AppPlatform.ios;

  bool get isMediumWindow => formFactor == AppFormFactor.medium;
  bool get isExpanded => formFactor == AppFormFactor.expanded;

  NavigationStyle get navigationStyle {
    if (isDesktop || formFactor != AppFormFactor.compact) {
      return NavigationStyle.sidebar;
    }
    if (isApple) return NavigationStyle.nativeStack;
    return NavigationStyle.bottomBar;
  }

  static AppPlatform get currentPlatform {
    if (kIsWeb) return AppPlatform.web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => AppPlatform.android,
      TargetPlatform.iOS => AppPlatform.ios,
      TargetPlatform.windows => AppPlatform.windows,
      TargetPlatform.macOS => AppPlatform.macos,
      TargetPlatform.linux => AppPlatform.linux,
      TargetPlatform.fuchsia => AppPlatform.fuchsia,
    };
  }

  factory PlatformProfile.fromWidth(
    double width, {
    AppPlatform? platform,
  }) {
    final formFactor = width < 600
        ? AppFormFactor.compact
        : width < 1024
        ? AppFormFactor.medium
        : AppFormFactor.expanded;
    return PlatformProfile(
      platform: platform ?? currentPlatform,
      formFactor: formFactor,
      width: width,
    );
  }

  static PlatformProfile of(BuildContext context) =>
      PlatformProfile.fromWidth(MediaQuery.sizeOf(context).width);
}
