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
    });

    test('uses medium layout from 600 to 1023 logical pixels', () {
      final profile = PlatformProfile.fromWidth(800, platform: AppPlatform.ios);
      expect(profile.formFactor, AppFormFactor.medium);
      expect(profile.isMediumWindow, isTrue);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
    });

    test('uses expanded layout from 1024 logical pixels', () {
      final profile = PlatformProfile.fromWidth(
        1280,
        platform: AppPlatform.windows,
      );
      expect(profile.formFactor, AppFormFactor.expanded);
      expect(profile.isDesktop, isTrue);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
    });

    test('web uses sidebar on wide windows', () {
      final profile = PlatformProfile.fromWidth(
        1440,
        platform: AppPlatform.web,
      );
      expect(profile.platform, AppPlatform.web);
      expect(profile.navigationStyle, NavigationStyle.sidebar);
    });
  });
}
