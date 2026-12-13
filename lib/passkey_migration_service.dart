import 'dart:convert';
import 'dart:math';

/// FIDO Credential Exchange Format (CXF) 1.0 passkey migration codec.
///
/// The CXF document contains private key material. Prefer native OS-mediated
/// credential exchange so the document stays in memory. The current UI offers
/// an explicitly confirmed plaintext-file fallback; callers must warn users
/// and persist imported records only inside the encrypted 2Password vault.
class PasskeyMigrationService {
  static const formatMajor = 1;
  static const formatMinor = 0;
  static final Random _random = Random.secure();

  String exportCxf({
    required List<Map<String, dynamic>> passkeys,
    required String accountUsername,
    required String accountEmail,
    required String exporterRpId,
    String exporterDisplayName = '2Password',
  }) {
    _validateRpId(exporterRpId);
    final items = <Map<String, dynamic>>[];
    for (final passkey in passkeys) {
      // CXF 1.0 explicitly excludes passkeys with non-zero signature counters.
      if ((passkey['signCount'] as int? ?? 0) != 0) continue;
      final credential = _toCxfCredential(passkey);
      items.add({
        'id': _randomId(),
        'title': (passkey['title'] as String?)?.trim().isNotEmpty == true
            ? (passkey['title'] as String).trim()
            : passkey['rpId'],
        'credentials': [credential],
      });
    }
    final payload = {
      'version': {'major': formatMajor, 'minor': formatMinor},
      'exporterRpId': exporterRpId,
      'exporterDisplayName': exporterDisplayName,
      'timestamp': DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000,
      'accounts': [
        {
          'id': _randomId(),
          'username': accountUsername,
          'email': accountEmail,
          'collections': <dynamic>[],
          'items': items,
        }
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Parses CXF 1.0 and returns only passkey credentials. Unknown credential
  /// types are ignored as required for forward-compatible CXF import.
  List<Map<String, dynamic>> importCxf(String source) {
    if (source.length > 20 * 1024 * 1024) {
      throw const FormatException('Passkey exchange file is too large.');
    }
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid CXF document.');
    }
    final version = decoded['version'];
    if (version is! Map ||
        version['major'] != formatMajor ||
        version['minor'] is! int ||
        (version['minor'] as int) < 0) {
      throw const FormatException('Unsupported CXF version.');
    }
    if (decoded['accounts'] is! List) {
      throw const FormatException('CXF accounts are missing.');
    }
    final imported = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final accountValue in decoded['accounts'] as List) {
      if (accountValue is! Map || accountValue['items'] is! List) {
        throw const FormatException('Invalid CXF account.');
      }
      for (final itemValue in accountValue['items'] as List) {
        if (itemValue is! Map || itemValue['credentials'] is! List) {
          throw const FormatException('Invalid CXF item.');
        }
        for (final credentialValue in itemValue['credentials'] as List) {
          if (credentialValue is! Map ||
              credentialValue['type'] != 'passkey') {
            continue;
          }
          final credential = Map<String, dynamic>.from(credentialValue);
          final record = _fromCxfCredential(credential, itemValue);
          final unique = '${record['rpId']}:${record['credentialId']}';
          if (seen.add(unique)) imported.add(record);
        }
      }
    }
    return imported;
  }

  Map<String, dynamic> _toCxfCredential(Map<String, dynamic> source) {
    final credentialId = source['credentialId'];
    final rpId = source['rpId'];
    final username = source['username'];
    final displayName = source['userDisplayName'] ?? username;
    final userHandle = source['userHandle'];
    final privateKey = source['privateKeyPkcs8'];
    if (credentialId is! String ||
        rpId is! String ||
        username is! String ||
        displayName is! String ||
        userHandle is! String ||
        privateKey is! String) {
      throw const FormatException('A passkey is missing required key material.');
    }
    _validateRpId(rpId);
    _decodeBase64Url(credentialId, 'credentialId');
    _decodeBase64Url(userHandle, 'userHandle');
    _validatePkcs8(privateKey);
    return {
      'type': 'passkey',
      'credentialId': credentialId,
      'rpId': rpId,
      'username': username,
      'userDisplayName': displayName,
      'userHandle': userHandle,
      'key': privateKey,
    };
  }

  Map<String, dynamic> _fromCxfCredential(
    Map<String, dynamic> credential,
    Map item,
  ) {
    final credentialId = credential['credentialId'];
    final rpId = credential['rpId'];
    final username = credential['username'];
    final displayName = credential['userDisplayName'];
    final userHandle = credential['userHandle'];
    final privateKey = credential['key'];
    if (credentialId is! String ||
        rpId is! String ||
        username is! String ||
        displayName is! String ||
        userHandle is! String ||
        privateKey is! String) {
      throw const FormatException('CXF passkey is missing required fields.');
    }
    _validateRpId(rpId);
    _decodeBase64Url(credentialId, 'credentialId');
    _decodeBase64Url(userHandle, 'userHandle');
    _validatePkcs8(privateKey);
    return {
      'id': _randomId(),
      'type': 'passkey',
      'title': (item['title'] as String?)?.trim().isNotEmpty == true
          ? (item['title'] as String).trim()
          : rpId,
      'rpId': rpId,
      'credentialId': credentialId,
      'username': username,
      'userDisplayName': displayName,
      'userHandle': userHandle,
      'privateKeyPkcs8': privateKey,
      // CXF requires importers to initialize the signature counter to zero.
      'signCount': 0,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  void _validateRpId(String rpId) {
    if (rpId.isEmpty ||
        rpId.length > 253 ||
        rpId.contains('://') ||
        rpId.contains('/') ||
        rpId.contains(':') ||
        rpId.contains(' ') ||
        rpId.startsWith('.') ||
        rpId.endsWith('.') ||
        !RegExp(r'^[a-zA-Z0-9.-]+$').hasMatch(rpId)) {
      throw const FormatException('Invalid WebAuthn relying-party ID.');
    }
    final labels = rpId.split('.');
    if (labels.any((label) =>
        label.isEmpty ||
        label.length > 63 ||
        label.startsWith('-') ||
        label.endsWith('-'))) {
      throw const FormatException('Invalid WebAuthn relying-party ID.');
    }
  }

  List<int> _decodeBase64Url(String value, String field) {
    try {
      final normalized = base64Url.normalize(value);
      final bytes = base64Url.decode(normalized);
      if (bytes.isEmpty) throw const FormatException();
      return bytes;
    } catch (_) {
      throw FormatException('Invalid base64url value for $field.');
    }
  }

  void _validatePkcs8(String encoded) {
    final bytes = _decodeBase64Url(encoded, 'key');
    // PKCS#8 PrivateKeyInfo is a DER SEQUENCE. This bounded structural check
    // rejects empty/arbitrary blobs; platform FIDO integration must additionally
    // parse the key and verify that it reproduces the registered public key.
    if (bytes.length < 16 || bytes.length > 16384 || bytes.first != 0x30) {
      throw const FormatException('Passkey private key is not valid PKCS#8 DER.');
    }
    var offset = 1;
    final firstLength = bytes[offset++];
    int contentLength;
    if ((firstLength & 0x80) == 0) {
      contentLength = firstLength;
    } else {
      final lengthBytes = firstLength & 0x7f;
      if (lengthBytes == 0 || lengthBytes > 4 || offset + lengthBytes > bytes.length) {
        throw const FormatException('Invalid PKCS#8 DER length.');
      }
      contentLength = 0;
      for (var i = 0; i < lengthBytes; i++) {
        contentLength = (contentLength << 8) | bytes[offset++];
      }
      if (contentLength < 128) {
        throw const FormatException('Non-canonical PKCS#8 DER length.');
      }
    }
    if (offset + contentLength != bytes.length) {
      throw const FormatException('Truncated or trailing PKCS#8 DER data.');
    }
  }

  String _randomId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}
