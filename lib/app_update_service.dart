import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'platform/update_installer_stub.dart'
    if (dart.library.io) 'platform/update_installer_io.dart'
    as installer;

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
  static const _isBetaBuild = bool.fromEnvironment('APP_BETA');
  static const _api =
      'https://api.github.com/repos/HexaGhost-09/2Password/releases/latest';
  static const _releasesApi =
      'https://api.github.com/repos/HexaGhost-09/2Password/releases?per_page=20';

  final http.Client _client;
  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  Future<AppRelease> check() async {
    final info = await PackageInfo.fromPlatform();
    final isBetaChannel = _isBetaBuild;
    final installedVersion = isBetaChannel ? '${info.version}-beta' : info.version;
    final response = await _client.get(
      Uri.parse(isBetaChannel ? _releasesApi : _api),
      headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': '2Password',
      },
    );
    if (response.statusCode != 200) {
      throw StateError('GitHub returned ${response.statusCode}.');
    }

    final Map<String, dynamic> data;
    if (isBetaChannel) {
      final releases = (jsonDecode(response.body) as List<dynamic>)
          .cast<Map<String, dynamic>>();
      final betaReleases = releases.where(
        (release) =>
            release['prerelease'] == true && release['draft'] != true,
      );
      data = betaReleases.isNotEmpty
          ? betaReleases.first
          : throw const FormatException(
              'No beta release is currently available.',
            );
    } else {
      data = jsonDecode(response.body) as Map<String, dynamic>;
    }

    final tag = (data['tag_name'] as String? ?? '').replaceFirst(
      RegExp(r'^v'),
      '',
    );
    final assets = (data['assets'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final apkAsset = assets.cast<Map<String, dynamic>?>().firstWhere(
      (asset) {
        final name = asset?['name'] as String? ?? '';
        return name == '2Password.apk' || name.endsWith('-android.apk');
      },
      orElse: () => null,
    );
    if (tag.isEmpty ||
        apkAsset == null ||
        apkAsset['browser_download_url'] is! String) {
      throw const FormatException(
        'The selected GitHub release does not contain an Android APK.',
      );
    }

    return AppRelease(
      version: tag,
      url:
          data['html_url'] as String? ??
          'https://github.com/HexaGhost-09/2Password/releases',
      apkUrl: apkAsset['browser_download_url'] as String,
      hasUpdate: _compare(tag, installedVersion) > 0,
    );
  }

  int _compare(String a, String b) {
    final pattern = RegExp(
      r'^(\d+)\.(\d+)\.(\d+)(?:-([0-9A-Za-z.-]+))?',
    );
    final left = pattern.firstMatch(a);
    final right = pattern.firstMatch(b);
    if (left == null || right == null) return a.compareTo(b);

    for (var i = 1; i <= 3; i++) {
      final comparison =
          int.parse(left.group(i)!).compareTo(int.parse(right.group(i)!));
      if (comparison != 0) return comparison;
    }

    final leftPre = left.group(4);
    final rightPre = right.group(4);
    if (leftPre == null && rightPre == null) return 0;
    if (leftPre == null) return 1;
    if (rightPre == null) return -1;

    final leftParts = leftPre.split('.');
    final rightParts = rightPre.split('.');
    for (var i = 0; i < leftParts.length && i < rightParts.length; i++) {
      final x = leftParts[i];
      final y = rightParts[i];
      if (x == y) continue;
      final xNumber = int.tryParse(x);
      final yNumber = int.tryParse(y);
      if (xNumber != null && yNumber != null) {
        return xNumber.compareTo(yNumber);
      }
      if (xNumber != null) return -1;
      if (yNumber != null) return 1;
      return x.compareTo(y);
    }
    return leftParts.length.compareTo(rightParts.length);
  }

  Future<void> downloadAndInstall(AppRelease release) async {
    final response = await _client.get(Uri.parse(release.apkUrl));
    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      throw StateError('Could not download the update APK.');
    }
    await installer.installAndroidApk(release.apkUrl, release.version);
  }

  void dispose() => _client.close();
}
