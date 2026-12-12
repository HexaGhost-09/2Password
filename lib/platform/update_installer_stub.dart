/// Web has no native APK installer. Platform-specific update delivery will
/// be provided by the browser or the platform's package manager.
Future<void> installAndroidApk(String url, String version) async {
  throw UnsupportedError(
    'Android APK installation is unavailable on this platform.',
  );
}
