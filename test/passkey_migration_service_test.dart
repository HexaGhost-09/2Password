import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:app/passkey_migration_service.dart';

void main() {
  group('PasskeyMigrationService', () {
    final migration = PasskeyMigrationService();
    final pkcs8 = base64Url
        .encode([
          0x30,
          0x4d,
          0x02,
          0x01,
          0x00,
          0x30,
          0x13,
          0x06,
          0x07,
          0x2a,
          0x86,
          0x48,
          0xce,
          0x3d,
          0x02,
          0x01,
          0x06,
          0x08,
          0x2a,
          0x86,
          0x48,
          0xce,
          0x3d,
          0x03,
          0x01,
          0x07,
          0x04,
          0x33,
          0x30,
          0x31,
          0x02,
          0x01,
          0x01,
          0x04,
          0x20,
          ...List<int>.filled(31, 0),
          1,
          0xa0,
          0x0a,
          0x06,
          0x08,
          0x2a,
          0x86,
          0x48,
          0xce,
          0x3d,
          0x03,
          0x01,
          0x07,
        ])
        .replaceAll('=', '');

    Map<String, dynamic> passkey({int signCount = 0}) => {
      'id': 'local-1',
      'title': 'Example',
      'rpId': 'example.com',
      'credentialId': 'Y3JlZGVudGlhbC1pZA',
      'username': 'alice',
      'userDisplayName': 'Alice',
      'userHandle': 'YWxpY2U',
      'privateKeyPkcs8': pkcs8,
      'signCount': signCount,
    };

    test('round-trips a passkey using CXF 1.0 fields', () {
      final document = migration.exportCxf(
        passkeys: [passkey()],
        accountUsername: 'alice',
        accountEmail: 'alice@example.com',
        exporterRpId: '2password.app',
      );
      final json = jsonDecode(document) as Map<String, dynamic>;
      expect(json['version'], {'major': 1, 'minor': 0});
      final imported = migration.importCxf(document);
      expect(imported, hasLength(1));
      expect(imported.single['rpId'], 'example.com');
      expect(imported.single['credentialId'], 'Y3JlZGVudGlhbC1pZA');
      expect(imported.single['privateKeyPkcs8'], pkcs8);
      expect(imported.single['signCount'], 0);
    });

    test('excludes passkeys with non-zero signature counters', () {
      final document = migration.exportCxf(
        passkeys: [passkey(signCount: 2)],
        accountUsername: 'alice',
        accountEmail: 'alice@example.com',
        exporterRpId: '2password.app',
      );
      final json = jsonDecode(document) as Map<String, dynamic>;
      final account = (json['accounts'] as List).single as Map;
      expect(account['items'], isEmpty);
    });

    test('ignores duplicate RP ID and credential ID pairs', () {
      final document = migration.exportCxf(
        passkeys: [passkey(), passkey()],
        accountUsername: 'alice',
        accountEmail: 'alice@example.com',
        exporterRpId: '2password.app',
      );
      expect(migration.importCxf(document), hasLength(1));
    });

    test('rejects invalid RP IDs and malformed private keys', () {
      expect(
        () => migration.exportCxf(
          passkeys: [passkey()..['rpId'] = 'https://example.com'],
          accountUsername: 'alice',
          accountEmail: 'alice@example.com',
          exporterRpId: '2password.app',
        ),
        throwsFormatException,
      );
      expect(
        () => migration.importCxf(
          jsonEncode({
            'version': {'major': 1, 'minor': 0},
            'accounts': [
              {
                'items': [
                  {
                    'title': 'Bad key',
                    'credentials': [
                      {
                        'type': 'passkey',
                        'credentialId': 'YQ',
                        'rpId': 'example.com',
                        'username': 'alice',
                        'userDisplayName': 'Alice',
                        'userHandle': 'YQ',
                        'key': 'bm90LXBrY3M4',
                      },
                    ],
                  },
                ],
              },
            ],
          }),
        ),
        throwsFormatException,
      );
    });

    test('rejects malformed PKCS#8 algorithm and EC private key bodies', () {
      final malformedAlgorithm = base64Url
          .encode([
            0x30,
            0x4d,
            0x02,
            0x01,
            0x00,
            0x30,
            0x13,
            0x06,
            0x07,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x02,
            0x01,
            0x06,
            0x08,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x03,
            0x01,
            0x08,
            0x04,
            0x33,
            0x30,
            0x31,
            0x02,
            0x01,
            0x01,
            0x04,
            0x20,
            ...List<int>.filled(31, 0),
            1,
            0xa0,
            0x0a,
            0x06,
            0x08,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x03,
            0x01,
            0x07,
          ])
          .replaceAll('=', '');
      expect(
        () => migration.exportCxf(
          passkeys: [passkey()..['privateKeyPkcs8'] = malformedAlgorithm],
          accountUsername: 'alice',
          accountEmail: 'alice@example.com',
          exporterRpId: '2password.app',
        ),
        throwsFormatException,
      );
      final malformedEcKey = base64Url
          .encode([
            0x30,
            0x4d,
            0x02,
            0x01,
            0x00,
            0x30,
            0x13,
            0x06,
            0x07,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x02,
            0x01,
            0x06,
            0x08,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x03,
            0x01,
            0x07,
            0x04,
            0x33,
            0x30,
            0x31,
            0x02,
            0x01,
            0x02,
            0x04,
            0x20,
            ...List<int>.filled(31, 0),
            1,
            0xa0,
            0x0a,
            0x06,
            0x08,
            0x2a,
            0x86,
            0x48,
            0xce,
            0x3d,
            0x03,
            0x01,
            0x07,
          ])
          .replaceAll('=', '');
      expect(
        () => migration.exportCxf(
          passkeys: [passkey()..['privateKeyPkcs8'] = malformedEcKey],
          accountUsername: 'alice',
          accountEmail: 'alice@example.com',
          exporterRpId: '2password.app',
        ),
        throwsFormatException,
      );
    });
  });
}
