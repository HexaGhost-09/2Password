import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'platform/update_installer_stub.dart'
    if (dart.library.io) 'platform/update_installer_io.dart' as installer;

class AppRelease {
  const AppRelease({
    required this.version,
    required this.url,
    required this.apkUrl,
    required this.hasUpdate,
  });
  final String version;
  final String url;
  final String apkUrl;
  final bool hasUpdate;
}

class AppUpdateService {
  static const _api =
      'https://api.github.com/repos/HexaGhost-09/2Password/releases/latest';
  final http.Client _client;
  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppRelease> check() async {
    final info = await PackageInfo.fromPlatform();
    final response = await _client.get(
      Uri.parse(_api),
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': '2Password-Android',
      },
    );
    if (response.statusCode != 200)
      throw StateError('GitHub returned ${response.statusCode}.');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final tag = (data['tag_name'] as String? ?? '').replaceFirst(
      RegExp(r'^v'),
      '',
    );
    final apk = (data['assets'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>()
        .where(
          (asset) => (asset['name'] as String? ?? '').endsWith('-android.apk'),
        )
        .cast<Map<String, dynamic>>()
        .toList();
    final apkAsset = apk.isEmpty ? null : apk.first;
    if (tag.isEmpty ||
        apkAsset == null ||
        apkAsset['browser_download_url'] is! String) {
      throw const FormatException(
        'The latest GitHub release does not contain an Android APK.',
      );
    }
    return AppRelease(
      version: tag,
      url:
          data['html_url'] as String? ??
          'https://github.com/HexaGhost-09/2Password/releases/latest',
      apkUrl: apkAsset['browser_download_url'] as String,
      hasUpdate: _compare(tag, info.version) > 0,
    );
  }

  int _compare(String a, String b) {
    final left = a
        .split(RegExp(r'[.+-]'))
        .map((v) => int.tryParse(v) ?? 0)
        .toList();
    final right = b
        .split(RegExp(r'[.+-]'))
        .map((v) => int.tryParse(v) ?? 0)
        .toList();
    for (var i = 0; i < 3; i++) {
      final x = i < left.length ? left[i] : 0;
      final y = i < right.length ? right[i] : 0;
      if (x != y) return x.compareTo(y);
    }
    return 0;
  }

  Future<void> downloadAndInstall(AppRelease release) async {
    final response = await _client.get(Uri.parse(release.apkUrl));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw StateError('Could not download the update APK.');
    }
    await installer.installAndroidApk(
      release.apkUrl,
      release.version,
    );
  }

  void dispose() => _client.close();
}
