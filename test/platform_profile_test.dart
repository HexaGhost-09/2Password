import 'package:flutter_test/flutter_test.dart';
import 'package:app/platform/platform_profile.dart';

void main() {
  group('PlatformProfile', () {
    test('uses compact layout below 600 logical pixels', () {
      final profile = PlatformProfile.fromWidth(
        599,
        platform: AppPlatform.android,
      );
      expect(profile.formFactor, AppFormFactor.compact);
      expect(profile.navigationStyle, NavigationStyle.bottomBar);
      expect(profile.supportsAndroidAutofill, isTrue);
      expect(profile.supportsAndroidApkInstall, isTrue);
    });

    test('uses medium layout from 600 to 1023 logical pixels', () {
      final profile = PlatformProfile.fromWidth(800, platform: AppPlatform.ios);
      expect(profile.formFactor, AppFormFactor.medium);
      expect(profile.isMediumWindow, isTrue);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
      expect(profile.supportsAndroidAutofill, isFalse);
      expect(profile.supportsCameraQr, isTrue);
    });

    test('uses expanded layout from 1024 logical pixels', () {
      final profile = PlatformProfile.fromWidth(
        1280,
        platform: AppPlatform.windows,
      );
      expect(profile.formFactor, AppFormFactor.expanded);
      expect(profile.isDesktop, isTrue);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
      expect(profile.supportsBiometrics, isTrue);
      expect(profile.supportsAndroidApkInstall, isFalse);
    });

    test('web uses sidebar on wide windows', () {
      final profile = PlatformProfile.fromWidth(
        1440,
        platform: AppPlatform.web,
      );
      expect(profile.platform, AppPlatform.web);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
      expect(profile.supportsFileImportExport, isTrue);
      expect(profile.supportsAndroidAutofill, isFalse);
    });

    test('compact iPhone uses native navigation style', () {
      final profile = PlatformProfile.fromWidth(390, platform: AppPlatform.ios);
      expect(profile.navigationStyle, NavigationStyle.nativeStack);
      expect(profile.supportsBiometrics, isTrue);
      expect(profile.supportsAndroidApkInstall, isFalse);
    });

    test('Windows and Linux do not expose camera QR support', () {
      final windows = PlatformProfile.fromWidth(
        1366,
        platform: AppPlatform.windows,
      );
      final linux = PlatformProfile.fromWidth(
        1366,
        platform: AppPlatform.linux,
      );
      expect(windows.supportsCameraQr, isFalse);
      expect(linux.supportsCameraQr, isFalse);
      expect(windows.supportsBiometrics, isTrue);
      expect(linux.supportsBiometrics, isFalse);
    });
  });
}
