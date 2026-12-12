import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<void> installAndroidApk(String url, String version) async {
  if (!Platform.isAndroid) {
    throw UnsupportedError('APK installation is only available on Android.');
  }
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Could not download the update APK.',
        uri: Uri.parse(url),
      );
    }
    final bytes = await response.fold<List<int>>(
      <int>[],
      (buffer, chunk) => buffer..addAll(chunk),
    );
    if (bytes.isEmpty) throw const FormatException('Downloaded APK is empty.');
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/2Password-${version}-android.apk');
    await file.writeAsBytes(bytes, flush: true);
    final result = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) throw StateError(result.message);
  } finally {
    client.close(force: true);
  }
}
