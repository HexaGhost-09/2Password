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
        },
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
          if (credentialValue is! Map || credentialValue['type'] != 'passkey') {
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
      throw const FormatException(
        'A passkey is missing required key material.',
      );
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
    if (labels.any(
      (label) =>
          label.isEmpty ||
          label.length > 63 ||
          label.startsWith('-') ||
          label.endsWith('-'),
    )) {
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
    if (bytes.length < 16 || bytes.length > 16384) {
      throw const FormatException(
        'Passkey private key is not valid PKCS#8 DER.',
      );
    }
    final root = _DerReader(bytes).readSingle(0x30);
    final fields = _DerReader(root.content).readAll();
    if (fields.length < 3 ||
        fields.length > 4 ||
        fields[0].tag != 0x02 ||
        fields[0].content.length != 1 ||
        fields[0].content.single != 0 ||
        fields[1].tag != 0x30 ||
        fields[2].tag != 0x04) {
      throw const FormatException('Invalid PKCS#8 PrivateKeyInfo structure.');
    }
    final algorithm = _DerReader(fields[1].content).readAll();
    if (algorithm.isEmpty || algorithm.first.tag != 0x06) {
      throw const FormatException('PKCS#8 algorithm identifier is missing.');
    }
    final oid = _oid(algorithm.first.content);
    final privateKey = fields[2].content;
    if (oid == '1.2.840.10045.2.1') {
      // WebAuthn ES256 credentials use a P-256 ECPrivateKey inside PKCS#8.
      if (algorithm.length != 2 ||
          algorithm[1].tag != 0x06 ||
          _oid(algorithm[1].content) != '1.2.840.10045.3.1.7') {
        throw const FormatException('Only P-256 EC passkeys are supported.');
      }
      _validateEcPrivateKey(privateKey);
    } else if (oid == '1.3.101.112') {
      // RFC 8410 Ed25519 wraps a 32-byte seed in one inner OCTET STRING.
      if (algorithm.length != 1 ||
          privateKey.length != 34 ||
          privateKey[0] != 0x04 ||
          privateKey[1] != 0x20) {
        throw const FormatException('Invalid Ed25519 PKCS#8 private key.');
      }
    } else {
      throw const FormatException('Unsupported PKCS#8 passkey algorithm.');
    }
    if (fields.length == 4 && fields[3].tag != 0xa0) {
      throw const FormatException('Invalid PKCS#8 attributes.');
    }
  }

  void _validateEcPrivateKey(List<int> encoded) {
    final ec = _DerReader(encoded).readSingle(0x30);
    final fields = _DerReader(ec.content).readAll();
    if (fields.length < 2 ||
        fields.length > 4 ||
        fields[0].tag != 0x02 ||
        fields[0].content.length != 1 ||
        fields[0].content.single != 1 ||
        fields[1].tag != 0x04 ||
        fields[1].content.length != 32) {
      throw const FormatException('Invalid P-256 ECPrivateKey structure.');
    }
    final scalar = _integer(fields[1].content);
    const order =
        'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551';
    if (scalar == BigInt.zero || scalar >= BigInt.parse(order, radix: 16)) {
      throw const FormatException('P-256 private scalar is out of range.');
    }
    List<BigInt>? encodedPublicPoint;
    for (final optional in fields.skip(2)) {
      if (optional.tag == 0xa0) {
        final parameters = _DerReader(optional.content).readSingle(0x06);
        if (_oid(parameters.content) != '1.2.840.10045.3.1.7') {
          throw const FormatException('EC private key is not on P-256.');
        }
      } else if (optional.tag == 0xa1) {
        final publicKey = _DerReader(optional.content).readSingle(0x03);
        if (publicKey.content.length != 66 ||
            publicKey.content.first != 0 ||
            publicKey.content[1] != 0x04) {
          throw const FormatException('Invalid uncompressed P-256 public key.');
        }
        encodedPublicPoint = [
          _integer(publicKey.content.sublist(2, 34)),
          _integer(publicKey.content.sublist(34, 66)),
        ];
      } else {
        throw const FormatException('Invalid EC private key field.');
      }
    }
    if (encodedPublicPoint != null &&
        !_matchesP256PublicPoint(scalar, encodedPublicPoint)) {
      throw const FormatException(
        'P-256 public and private key values do not match.',
      );
    }
  }

  BigInt _integer(List<int> bytes) => bytes.fold(
    BigInt.zero,
    (value, byte) => (value << 8) | BigInt.from(byte),
  );

  bool _matchesP256PublicPoint(BigInt scalar, List<BigInt> supplied) {
    final p = BigInt.parse(
      'ffffffff00000001000000000000000000000000ffffffffffffffffffffffff',
      radix: 16,
    );
    final gx = BigInt.parse(
      '6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296',
      radix: 16,
    );
    final gy = BigInt.parse(
      '4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5',
      radix: 16,
    );
    final a = p - BigInt.from(3);
    final mod = (BigInt value) => (value % p + p) % p;
    final inverse = (BigInt value) => value.modPow(p - BigInt.from(2), p);
    List<BigInt>? add(List<BigInt>? left, List<BigInt>? right) {
      if (left == null) return right;
      if (right == null) return left;
      final x1 = left[0], y1 = left[1], x2 = right[0], y2 = right[1];
      if (x1 == x2 && mod(y1 + y2) == BigInt.zero) return null;
      final slope = x1 == x2 && y1 == y2
          ? mod(
              (BigInt.from(3) * x1 * x1 + a) *
                  inverse(mod(BigInt.from(2) * y1)),
            )
          : mod((y2 - y1) * inverse(mod(x2 - x1)));
      final x3 = mod(slope * slope - x1 - x2);
      return [x3, mod(slope * (x1 - x3) - y1)];
    }

    if (supplied[0] >= p ||
        supplied[1] >= p ||
        mod(
              supplied[1] * supplied[1] -
                  (supplied[0] * supplied[0] * supplied[0] +
                      a * supplied[0] +
                      BigInt.parse(
                        '5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b',
                        radix: 16,
                      )),
            ) !=
            BigInt.zero) {
      return false;
    }
    List<BigInt>? result;
    List<BigInt>? addend = [gx, gy];
    var remaining = scalar;
    while (remaining > BigInt.zero) {
      if (remaining.isOdd) result = add(result, addend);
      addend = add(addend, addend);
      remaining >>= 1;
    }
    return result != null &&
        result[0] == supplied[0] &&
        result[1] == supplied[1];
  }

  String _oid(List<int> bytes) {
    if (bytes.isEmpty) throw const FormatException('Invalid DER object ID.');
    final arcs = <int>[bytes.first ~/ 40, bytes.first % 40];
    var value = 0;
    var open = false;
    for (final byte in bytes.skip(1)) {
      if (!open && byte == 0x80)
        throw const FormatException('Invalid DER object ID.');
      value = (value << 7) | (byte & 0x7f);
      open = (byte & 0x80) != 0;
      if (!open) {
        arcs.add(value);
        value = 0;
      }
    }
    if (open) throw const FormatException('Truncated DER object ID.');
    return arcs.join('.');
  }

  String _randomId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }
}

class _DerElement {
  const _DerElement(this.tag, this.content);
  final int tag;
  final List<int> content;
}

/// Small strict DER reader. It rejects indefinite and non-canonical lengths,
/// truncation, and trailing bytes before a key reaches the vault.
class _DerReader {
  _DerReader(this.bytes);
  final List<int> bytes;

  _DerElement readSingle(int expectedTag) {
    final values = readAll();
    if (values.length != 1 || values.single.tag != expectedTag) {
      throw const FormatException('Invalid PKCS#8 DER element.');
    }
    return values.single;
  }

  List<_DerElement> readAll() {
    final result = <_DerElement>[];
    var offset = 0;
    while (offset < bytes.length) {
      final tag = bytes[offset++];
      if (offset >= bytes.length)
        throw const FormatException('Truncated DER length.');
      final first = bytes[offset++];
      var length = 0;
      if ((first & 0x80) == 0) {
        length = first;
      } else {
        final count = first & 0x7f;
        if (count == 0 ||
            count > 4 ||
            offset + count > bytes.length ||
            bytes[offset] == 0) {
          throw const FormatException('Invalid DER length.');
        }
        for (var i = 0; i < count; i++)
          length = (length << 8) | bytes[offset++];
        if (length < 128)
          throw const FormatException('Non-canonical DER length.');
      }
      if (length > bytes.length - offset)
        throw const FormatException('Truncated DER value.');
      result.add(_DerElement(tag, bytes.sublist(offset, offset + length)));
      offset += length;
    }
    return result;
  }
}
