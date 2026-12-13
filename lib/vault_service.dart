import 'dart:convert';
import 'dart:math';

import 'package:archive/archive.dart';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'platform/ios_shared_vault.dart';
import 'passkey_migration_service.dart';
import 'package:local_auth/local_auth.dart';

abstract interface class VaultStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureVaultStorage implements VaultStorage {
  SecureVaultStorage()
    : _storage = const FlutterSecureStorage(
        mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      );
  final FlutterSecureStorage _storage;
  static const _key = '2password.encrypted.vault.v1';

  @override
  Future<String?> read() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final shared = await IOSSharedVault.readEncryptedVault();
        if (shared != null) return shared;
        // One-time migration from the previous FlutterSecureStorage location.
        final legacy = await _storage.read(key: _key);
        if (legacy != null) {
          try {
            await IOSSharedVault.writeEncryptedVault(legacy);
          } on PlatformException {
            // Keep the legacy copy usable if App Group provisioning is not
            // available yet. The extension remains unavailable until fixed.
          }
        }
        return legacy;
      } on PlatformException {
        return _storage.read(key: _key);
      } on MissingPluginException {
        return _storage.read(key: _key);
      }
    }
    return _storage.read(key: _key);
  }

  @override
  Future<void> write(String value) async {
    await _storage.write(key: _key, value: value);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await IOSSharedVault.writeEncryptedVault(value);
      } on PlatformException {
        // The app keeps its encrypted local copy; extension sharing requires
        // the App Group to be registered and present in the provisioning profile.
      } on MissingPluginException {
        // Preserve compatibility with iOS builds before the native bridge.
      }
    }
  }

  @override
  Future<void> delete() async {
    await _storage.delete(key: _key);
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        await IOSSharedVault.deleteEncryptedVault();
        await IOSSharedVault.deleteProtectedVaultKey();
      } on PlatformException {
        // The local vault is still deleted; stale shared data is inaccessible
        // without its protected Keychain key.
      } on MissingPluginException {
        // Preserve compatibility with iOS builds before the native bridge.
      }
    }
  }
}

abstract interface class BiometricAuthenticator {
  Future<bool> authenticate({required String reason});
}

class LocalBiometricAuthenticator implements BiometricAuthenticator {
  final LocalAuthentication _authentication = LocalAuthentication();

  @override
  Future<bool> authenticate({required String reason}) =>
      _authentication.authenticate(
        localizedReason: reason,
        // Windows Hello does not expose a biometric-only mode.
        biometricOnly: defaultTargetPlatform != TargetPlatform.windows,
        persistAcrossBackgrounding: true,
      );
}

abstract interface class BiometricKeyStorage {
  Future<bool> get isEnabled;
  Future<void> write(String key);
  Future<String?> read();
  Future<void> delete();
}

/// The derived vault key is stored in a separate platform-secure namespace.
/// Access is gated by a fresh system authentication challenge.
class SecureBiometricKeyStorage implements BiometricKeyStorage {
  SecureBiometricKeyStorage()
    : _protected = FlutterSecureStorage(
        aOptions: AndroidOptions(storageNamespace: '2password_biometric'),
        mOptions: const MacOsOptions(usesDataProtectionKeychain: false),
      ),
      _settings = const FlutterSecureStorage(
        mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      );

  final FlutterSecureStorage _protected;
  final FlutterSecureStorage _settings;
  static const _keyName = '2password.biometric.vault-key.v1';
  static const _enabledName = '2password.biometric.enabled.v1';

  @override
  Future<bool> get isEnabled async =>
      await _settings.read(key: _enabledName) == 'true';

  @override
  Future<void> write(String key) async {
    await _protected.write(key: _keyName, value: key);
    await _settings.write(key: _enabledName, value: 'true');
  }

  @override
  Future<String?> read() => _protected.read(key: _keyName);

  @override
  Future<void> delete() async {
    await _protected.delete(key: _keyName);
    await _settings.delete(key: _enabledName);
  }
}

class MemoryVaultStorage implements VaultStorage {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> delete() async => value = null;
}

class VaultService extends ChangeNotifier {
  VaultService({
    VaultStorage? storage,
    BiometricKeyStorage? biometricStorage,
    BiometricAuthenticator? biometricAuthenticator,
    int memoryKiB = _argonMemory,
    int iterations = _argonIterations,
    int backupMemoryKiB = _argonMemory,
    int backupIterations = _argonIterations,
  }) : _storage = storage ?? SecureVaultStorage(),
       _biometricStorage = biometricStorage ?? SecureBiometricKeyStorage(),
       _biometricAuthenticator =
           biometricAuthenticator ?? LocalBiometricAuthenticator(),
       _memoryKiB = memoryKiB,
       _iterations = iterations,
       _backupMemoryKiB = backupMemoryKiB,
       _backupIterations = backupIterations,
       _kdf = Argon2id(
         memory: memoryKiB,
         parallelism: 1,
         iterations: iterations,
         hashLength: 32,
       );

  final VaultStorage _storage;
  final FlutterSecureStorage _preferences = const FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
  );
  static const _idleTimeoutKey = '2password.security.idle-timeout-minutes.v1';
  static const _onboardingKey = '2password.onboarding.completed.v1';
  Future<bool> shouldShowOnboarding() async =>
      await _preferences.read(key: _onboardingKey) != 'true';
  Future<void> completeOnboarding() =>
      _preferences.write(key: _onboardingKey, value: 'true');
  static const supportedIdleTimeouts = <int>[1, 5, 10, 15, 30, 60];

  Future<int> getIdleTimeoutMinutes() async {
    final raw = await _preferences.read(key: _idleTimeoutKey);
    final value = int.tryParse(raw ?? '') ?? 5;
    return supportedIdleTimeouts.contains(value) ? value : 5;
  }

  Future<void> setIdleTimeoutMinutes(int minutes) async {
    if (!supportedIdleTimeouts.contains(minutes)) {
      throw ArgumentError('Unsupported inactivity timeout.');
    }
    await _preferences.write(key: _idleTimeoutKey, value: minutes.toString());
  }

  final BiometricKeyStorage _biometricStorage;
  final BiometricAuthenticator _biometricAuthenticator;
  static const _formatVersion = 1;
  static const _argonMemory = 19456;
  static const _argonIterations = 2;
  final int _memoryKiB;
  final int _iterations;
  final int _backupMemoryKiB;
  final int _backupIterations;
  final Argon2id _kdf;
  final _cipher = AesGcm.with256bits();

  bool isReady = false;
  bool hasVault = false;
  bool isUnlocked = false;
  List<Map<String, dynamic>> entries = [];
  List<Map<String, dynamic>> deletedEntries = [];
  List<Map<String, dynamic>> authenticatorCodes = [];
  List<Map<String, dynamic>> passkeys = [];
  final PasskeyMigrationService _passkeyMigration = PasskeyMigrationService();
  List<Map<String, String>> recentPasswordNotifications = [];
  List<int>? _key;

  Future<void> initialize() async {
    hasVault = await _storage.read() != null;
    isReady = true;
    notifyListeners();
  }

  Future<void> createVault(String password) async {
    if (password.length < 12) {
      throw ArgumentError(
        'Use at least 12 characters for your master password.',
      );
    }
    if (await _storage.read() != null) {
      throw StateError('A vault already exists on this device.');
    }
    final salt = _randomBytes(16);
    final key = await _derive(password, salt);
    _key = key;
    entries = [];
    deletedEntries = [];
    authenticatorCodes = [];
    passkeys = [];
    try {
      await _persist(salt);
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await IOSSharedVault.storeProtectedVaultKey(key);
        } on PlatformException {
          // Keep local vault creation available when App Group provisioning
          // has not yet been configured for this signing team.
        } on MissingPluginException {
          // Older native builds can still create and use a local vault.
        }
      }
    } catch (_) {
      _key = null;
      entries = [];
      deletedEntries = [];
      authenticatorCodes = [];
      isUnlocked = false;
      hasVault = false;
      rethrow;
    }
    hasVault = true;
    isUnlocked = true;
    notifyListeners();
  }

  Future<bool> unlock(String password) async {
    final raw = await _storage.read();
    if (raw == null) return false;
    try {
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      _validateEnvelope(envelope);
      final salt = base64Decode(envelope['salt'] as String);
      final key = await _derive(password, salt);
      return await _restoreWithKey(raw, key);
    } catch (_) {
      return false;
    }
  }

  Future<bool> unlockWithBiometrics() async {
    try {
      final authenticated = await _biometricAuthenticator.authenticate(
        reason: 'Unlock your 2Password vault',
      );
      if (!authenticated) return false;
      final encodedKey = await _biometricStorage.read();
      final raw = await _storage.read();
      if (encodedKey == null || raw == null) return false;
      final key = base64Decode(encodedKey);
      if (key.length != 32) return false;
      return await _restoreWithKey(raw, key);
    } catch (_) {
      return false;
    }
  }

  Future<bool> get biometricUnlockEnabled => _biometricStorage.isEnabled;

  Future<void> enableBiometricUnlock() async {
    _requireUnlocked();
    final authenticated = await _biometricAuthenticator.authenticate(
      reason: 'Confirm your biometrics to enable biometric unlock',
    );
    if (!authenticated) {
      throw StateError('Biometric authentication was not completed.');
    }
    await _biometricStorage.write(base64Encode(_key!));
  }

  Future<void> disableBiometricUnlock() => _biometricStorage.delete();

  void _validateEnvelope(Map<String, dynamic> envelope) {
    if (envelope['version'] != _formatVersion ||
        envelope['kdf'] != 'argon2id' ||
        envelope['cipher'] != 'aes-256-gcm' ||
        envelope['memory_kib'] != _memoryKiB ||
        envelope['iterations'] != _iterations ||
        envelope['parallelism'] != 1) {
      throw const FormatException('Unsupported vault parameters.');
    }
    final salt = base64Decode(envelope['salt'] as String);
    final nonce = base64Decode(envelope['nonce'] as String);
    final mac = base64Decode(envelope['mac'] as String);
    if (salt.length != 16 || nonce.length != 12 || mac.length != 16) {
      throw const FormatException('Invalid vault envelope lengths.');
    }
  }

  Future<bool> _restoreWithKey(String raw, List<int> key) async {
    try {
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      _validateEnvelope(envelope);
      final nonce = base64Decode(envelope['nonce'] as String);
      final cipherText = base64Decode(envelope['ciphertext'] as String);
      final mac = base64Decode(envelope['mac'] as String);
      final clear = await _cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
        secretKey: SecretKey(key),
      );
      final decoded = jsonDecode(utf8.decode(clear));
      // Older vaults stored a bare entries array. Read it unchanged and migrate
      // on the next successful save.
      final rawEntries = decoded is List
          ? decoded
          : (decoded as Map)['entries'] as List;
      final restoredDeleted = decoded is Map
          ? ((decoded['deletedEntries'] as List<dynamic>? ?? [])
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList())
          : <Map<String, dynamic>>[];
      final restoredCodes = decoded is Map
          ? ((decoded['authenticatorCodes'] as List<dynamic>? ?? [])
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList())
          : <Map<String, dynamic>>[];
      final restoredPasskeys = decoded is Map && decoded['passkeys'] is List
          ? (decoded['passkeys'] as List)
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList()
          : <Map<String, dynamic>>[];
      final restoredEntries = rawEntries.map((item) {
        final entry = Map<String, dynamic>.from(item as Map);
        entry['category'] = (entry['category'] as String?) ?? 'Uncategorized';
        final rawHistory = entry['passwordHistory'];
        entry['passwordHistory'] = rawHistory is List
            ? rawHistory
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .where(
                    (item) =>
                        item['password'] is String &&
                        (item['password'] as String).isNotEmpty,
                  )
                  .take(10)
                  .toList()
            : <Map<String, dynamic>>[];
        final legacySecret = entry.remove('totpSecret') as String?;
        if (legacySecret != null && legacySecret.isNotEmpty) {
          restoredCodes.add({
            'id': 'migrated-${entry['id']}',
            'issuer': entry['title'] ?? 'Authenticator',
            'account': entry['username'] ?? '',
            'secret': legacySecret,
            'digits': 6,
            'period': 30,
          });
        }
        return entry;
      }).toList();
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        try {
          await IOSSharedVault.storeProtectedVaultKey(key);
        } on PlatformException {
          // Do not block normal vault access if App Group provisioning has
          // not been completed. The Credential Provider cannot unlock yet.
        } on MissingPluginException {
          // Older native builds can still unlock the local vault.
        }
      }
      _key = key;
      entries = restoredEntries;
      deletedEntries = restoredDeleted;
      authenticatorCodes = restoredCodes;
      passkeys = restoredPasskeys;
      hasVault = true;
      isUnlocked = true;
      notifyListeners();
      return true;
    } on SecretBoxAuthenticationError {
      return false;
    } on FormatException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<List<int>> _derive(String password, List<int> salt) async {
    final key = await _kdf.deriveKeyFromPassword(
      password: password,
      nonce: salt,
    );
    return key.extractBytes();
  }

  List<int> _randomBytes(int length) =>
      List<int>.generate(length, (_) => Random.secure().nextInt(256));

  Future<void> _persist([List<int>? existingSalt]) async {
    final key = _key;
    if (key == null) throw StateError('Vault is locked.');
    final current = await _storage.read();
    final salt =
        existingSalt ??
        (current == null
            ? _randomBytes(16)
            : base64Decode(
                (jsonDecode(current) as Map<String, dynamic>)['salt'] as String,
              ));
    if (salt.length != 16) {
      throw const FormatException('Invalid vault salt.');
    }
    final nonce = _cipher.newNonce();
    final box = await _cipher.encrypt(
      utf8.encode(
        jsonEncode({
          'entries': entries,
          'deletedEntries': deletedEntries,
          'authenticatorCodes': authenticatorCodes,
          'passkeys': passkeys,
        }),
      ),
      secretKey: SecretKey(key),
      nonce: nonce,
    );
    await _storage.write(
      jsonEncode({
        'version': _formatVersion,
        'kdf': 'argon2id',
        'memory_kib': _memoryKiB,
        'iterations': _iterations,
        'parallelism': 1,
        'salt': base64Encode(salt),
        'cipher': 'aes-256-gcm',
        'nonce': base64Encode(box.nonce),
        'ciphertext': base64Encode(box.cipherText),
        'mac': base64Encode(box.mac.bytes),
      }),
    );
  }

  /// Creates a portable backup encrypted with a password independent from
  /// the device's master password. The plaintext vault is never written to disk.
  Future<String> exportEncryptedBackup(String backupPassword) async {
    _requireUnlocked();
    if (backupPassword.length < 12) {
      throw ArgumentError(
        'Use at least 12 characters for the backup password.',
      );
    }
    final salt = _randomBytes(16);
    final kdf = Argon2id(
      memory: _backupMemoryKiB,
      parallelism: 1,
      iterations: _backupIterations,
      hashLength: 32,
    );
    final key = await kdf.deriveKeyFromPassword(
      password: backupPassword,
      nonce: salt,
    );
    final nonce = _cipher.newNonce();
    final payload = utf8.encode(
      jsonEncode({
        'schemaVersion': 1,
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'entries': entries,
        'deletedEntries': deletedEntries,
        'authenticatorCodes': authenticatorCodes,
        'passkeys': passkeys,
      }),
    );
    final box = await _cipher.encrypt(payload, secretKey: key, nonce: nonce);
    return jsonEncode({
      'format': '2password-encrypted-backup',
      'version': 1,
      'kdf': 'argon2id',
      'memory_kib': _backupMemoryKiB,
      'iterations': _backupIterations,
      'parallelism': 1,
      'salt': base64Encode(salt),
      'cipher': 'aes-256-gcm',
      'nonce': base64Encode(box.nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
  }

  Future<Map<String, dynamic>> _decryptBackup(
    String backup,
    String backupPassword,
  ) async {
    final envelope = jsonDecode(backup);
    if (envelope is! Map<String, dynamic> ||
        envelope['format'] != '2password-encrypted-backup' ||
        envelope['version'] != 1 ||
        envelope['kdf'] != 'argon2id' ||
        envelope['memory_kib'] != _backupMemoryKiB ||
        envelope['iterations'] != _backupIterations ||
        envelope['parallelism'] != 1 ||
        envelope['cipher'] != 'aes-256-gcm') {
      throw const FormatException('Unsupported backup format or parameters.');
    }
    final salt = base64Decode(envelope['salt'] as String);
    final nonce = base64Decode(envelope['nonce'] as String);
    final mac = base64Decode(envelope['mac'] as String);
    final ciphertext = base64Decode(envelope['ciphertext'] as String);
    if (salt.length != 16 ||
        nonce.length != 12 ||
        mac.length != 16 ||
        ciphertext.isEmpty) {
      throw const FormatException('Invalid encrypted backup.');
    }
    final kdf = Argon2id(
      memory: _backupMemoryKiB,
      parallelism: 1,
      iterations: _backupIterations,
      hashLength: 32,
    );
    final key = await kdf.deriveKeyFromPassword(
      password: backupPassword,
      nonce: salt,
    );
    final clear = await _cipher.decrypt(
      SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
    );
    final decoded = jsonDecode(utf8.decode(clear));
    if (decoded is! Map<String, dynamic> ||
        decoded['schemaVersion'] != 1 ||
        decoded['entries'] is! List ||
        decoded['authenticatorCodes'] is! List ||
        (decoded['passkeys'] != null && decoded['passkeys'] is! List) ||
        (decoded['deletedEntries'] != null &&
            decoded['deletedEntries'] is! List)) {
      throw const FormatException('Backup contents are invalid.');
    }
    final restoredEntries = (decoded['entries'] as List).map((item) {
      if (item is! Map) throw const FormatException('Invalid login record.');
      final entry = Map<String, dynamic>.from(item);
      if (entry['id'] is! String || entry['title'] is! String) {
        throw const FormatException('A vault record is incomplete.');
      }
      final type = entry['type'] ?? 'login';
      if (!const [
        'login',
        'secureNote',
        'identity',
        'paymentCard',
      ].contains(type)) {
        throw const FormatException('Unsupported vault item type.');
      }
      entry['type'] = type;
      entry['username'] = entry['username'] is String ? entry['username'] : '';
      entry['password'] = entry['password'] is String ? entry['password'] : '';
      entry['notes'] = entry['notes'] is String ? entry['notes'] : '';
      final rawFields = entry['fields'];
      if (rawFields != null && rawFields is! Map) {
        throw const FormatException('Invalid vault item fields.');
      }
      entry['fields'] = rawFields == null
          ? <String, String>{}
          : rawFields.map((key, value) {
              if (key is! String || value is! String) {
                throw const FormatException('Invalid vault item field.');
              }
              return MapEntry(key, value);
            });
      entry['category'] = entry['category'] is String
          ? entry['category']
          : 'Uncategorized';
      entry['favorite'] = entry['favorite'] == true;
      return entry;
    }).toList();
    final restoredCodes = (decoded['authenticatorCodes'] as List).map((item) {
      if (item is! Map)
        throw const FormatException('Invalid authenticator record.');
      final code = Map<String, dynamic>.from(item);
      if (code['id'] is! String ||
          code['issuer'] is! String ||
          code['account'] is! String ||
          code['secret'] is! String ||
          code['digits'] is! int ||
          code['period'] is! int) {
        throw const FormatException('An authenticator record is incomplete.');
      }
      final secret = code['secret'] as String;
      if (!RegExp(r'^[A-Z2-7]{16,}$').hasMatch(secret) ||
          (code['digits'] as int) < 6 ||
          (code['digits'] as int) > 8 ||
          (code['period'] as int) < 15 ||
          (code['period'] as int) > 120) {
        throw const FormatException('An authenticator record is invalid.');
      }
      return code;
    }).toList();
    final restoredDeleted = ((decoded['deletedEntries'] as List?) ?? []).map((
      item,
    ) {
      if (item is! Map) throw const FormatException('Invalid trash record.');
      final entry = Map<String, dynamic>.from(item);
      if (entry['id'] is! String || entry['title'] is! String)
        throw const FormatException('A deleted record is incomplete.');
      return entry;
    }).toList();
    return {
      'entries': restoredEntries,
      'deletedEntries': restoredDeleted,
      'authenticatorCodes': restoredCodes,
      'passkeys': ((decoded['passkeys'] as List?) ?? []).map((item) {
        if (item is! Map) throw const FormatException('Invalid passkey record.');
        final passkey = Map<String, dynamic>.from(item);
        for (final field in ['id', 'title', 'rpId', 'credentialId', 'username', 'userDisplayName', 'userHandle', 'privateKeyPkcs8']) {
          if (passkey[field] is! String || (passkey[field] as String).isEmpty) {
            throw const FormatException('A passkey record is incomplete.');
          }
        }
        passkey['signCount'] = passkey['signCount'] is int && passkey['signCount'] >= 0 ? passkey['signCount'] : 0;
        return passkey;
      }).toList(),
    };
  }

  /// Imports into the currently unlocked vault, retaining its master password.
  Future<void> restoreEncryptedBackup(
    String backup,
    String backupPassword,
  ) async {
    _requireUnlocked();
    final restored = await _decryptBackup(backup, backupPassword);
    await _commitMutation(() {
      entries = restored['entries'] as List<Map<String, dynamic>>;
      deletedEntries = restored['deletedEntries'] as List<Map<String, dynamic>>;
      authenticatorCodes =
          restored['authenticatorCodes'] as List<Map<String, dynamic>>;
      passkeys = restored['passkeys'] as List<Map<String, dynamic>>;
    });
  }

  int get passkeysExcludedFromCxfExport =>
      passkeys.where((item) => (item['signCount'] as int? ?? 0) != 0).length;

  /// Creates an interoperable FIDO CXF 1.0 passkey export.
  /// Passkey private keys remain inside this encrypted vault until the caller
  /// explicitly initiates a user-authorized credential exchange.
  String exportPasskeysCxf({
    required String accountUsername,
    required String accountEmail,
  }) {
    _requireUnlocked();
    return _passkeyMigration.exportCxf(
      passkeys: passkeys,
      accountUsername: accountUsername,
      accountEmail: accountEmail,
      exporterRpId: '2password.app',
      exporterDisplayName: '2Password',
    );
  }

  /// Imports CXF passkeys into the encrypted vault. Duplicate RP ID + credential
  /// ID pairs are ignored. Imported signature counters start at zero per CXF.
  Future<int> importPasskeysCxf(String document) async {
    _requireUnlocked();
    final incoming = _passkeyMigration.importCxf(document);
    final existing = passkeys
        .map((item) => '${item['rpId']}:${item['credentialId']}')
        .toSet();
    final additions = incoming.where((item) =>
        existing.add('${item['rpId']}:${item['credentialId']}')).toList();
    if (additions.isEmpty) return 0;
    await _commitMutation(() => passkeys.addAll(additions));
    return additions.length;
  }

  Map<String, dynamic> _portablePayload() {
    _requireUnlocked();
    return {
      'format': '2password-portable-export',
      'version': 1,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
      'entries': entries,
      'authenticatorCodes': authenticatorCodes,
      // Passkey private keys are deliberately excluded from generic plaintext
      // JSON/CSV exports. Use the explicit, user-authorized CXF export instead.
    };
  }

  String exportPortableJson() =>
      const JsonEncoder.withIndent('  ').convert(_portablePayload());

  String _csvCell(Object? value) {
    final text = value?.toString() ?? '';
    if (text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"' + text.replaceAll('"', '""') + '"';
    }
    return text;
  }

  String exportPortableCsv() {
    _portablePayload();
    const columns = [
      'type',
      'title',
      'username',
      'password',
      'website',
      'notes',
      'category',
      'favorite',
      'fields_json',
      'issuer',
      'account',
      'secret',
      'digits',
      'period',
    ];
    final rows = <List<String>>[columns];
    for (final entry in entries) {
      final fields = Map<String, dynamic>.from(
        (entry['fields'] as Map?) ?? const {},
      );
      rows.add([
        (entry['type'] ?? 'login').toString(),
        (entry['title'] ?? '').toString(),
        (entry['username'] ?? '').toString(),
        (entry['password'] ?? '').toString(),
        (fields['website'] ?? '').toString(),
        (entry['notes'] ?? '').toString(),
        (entry['category'] ?? 'Uncategorized').toString(),
        entry['favorite'] == true ? 'true' : 'false',
        jsonEncode(fields),
        '',
        '',
        '',
        '',
        '',
      ]);
    }
    for (final code in authenticatorCodes) {
      rows.add([
        'authenticator',
        '',
        '',
        '',
        '',
        '',
        '',
        'false',
        '{}',
        (code['issuer'] ?? '').toString(),
        (code['account'] ?? '').toString(),
        (code['secret'] ?? '').toString(),
        (code['digits'] ?? 6).toString(),
        (code['period'] ?? 30).toString(),
      ]);
    }
    return rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
  }

  List<List<String>> _parseCsv(String source) {
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var quoted = false;
    for (var i = 0; i < source.length; i++) {
      final char = source[i];
      if (quoted) {
        if (char == '"' && i + 1 < source.length && source[i + 1] == '"') {
          cell.write('"');
          i++;
        } else if (char == '"') {
          quoted = false;
        } else {
          cell.write(char);
        }
      } else if (char == '"' && cell.isEmpty) {
        quoted = true;
      } else if (char == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (char == '\n' || char == '\r') {
        if (char == '\r' && i + 1 < source.length && source[i + 1] == '\n') {
          i++;
        }
        row.add(cell.toString());
        cell.clear();
        if (row.any((value) => value.isNotEmpty)) rows.add(row);
        row = <String>[];
      } else {
        cell.write(char);
      }
    }
    if (quoted)
      throw const FormatException('CSV contains an unfinished quoted field.');
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString());
      if (row.any((value) => value.isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  Map<String, dynamic> _portableEntry(Map raw, int index) {
    final item = Map<String, dynamic>.from(raw);
    final login = item['login'] is Map
        ? Map<String, dynamic>.from(item['login'] as Map)
        : <String, dynamic>{};
    final rawType = item['type'];
    final type = switch (rawType) {
      2 => 'secureNote',
      3 => 'paymentCard',
      4 => 'identity',
      _ => switch (rawType?.toString().toLowerCase()) {
        'securenote' => 'secureNote',
        'identity' => 'identity',
        'paymentcard' || 'creditcard' => 'paymentCard',
        _ => 'login',
      },
    };
    final fields = <String, String>{};
    final rawFields = item['fields'];
    if (rawFields is Map) {
      for (final field in rawFields.entries) {
        if (field.key is String && field.value != null) {
          fields[field.key as String] = field.value.toString();
        }
      }
    }
    var website = (item['website'] ?? item['login_uri'] ?? item['url'] ?? '')
        .toString();
    final uris = login['uris'];
    if (website.isEmpty &&
        uris is List &&
        uris.isNotEmpty &&
        uris.first is Map) {
      website = (uris.first as Map)['uri']?.toString() ?? '';
    }
    if (website.isNotEmpty) fields['website'] = website;
    final rawHistory = item['passwordHistory'];
    final passwordHistory = rawHistory is List
        ? rawHistory
              .whereType<Map>()
              .map((historyItem) => Map<String, dynamic>.from(historyItem))
              .where(
                (historyItem) =>
                    historyItem['password'] is String &&
                    (historyItem['password'] as String).isNotEmpty,
              )
              .take(10)
              .toList()
        : <Map<String, dynamic>>[];
    final title = (item['title'] ?? item['name'] ?? 'Imported item')
        .toString()
        .trim();
    if (title.isEmpty)
      throw const FormatException('An imported item has no title.');
    return {
      'id':
          'import-' +
          DateTime.now().microsecondsSinceEpoch.toString() +
          '-' +
          index.toString(),
      'type': type,
      'fields': fields,
      'title': title,
      'username':
          (item['username'] ??
                  item['login_username'] ??
                  login['username'] ??
                  '')
              .toString(),
      'password':
          (item['password'] ??
                  item['login_password'] ??
                  login['password'] ??
                  '')
              .toString(),
      'notes': (item['notes'] ?? item['notesPlain'] ?? '').toString(),
      'category': (item['category'] ?? item['folder'] ?? 'Uncategorized')
          .toString(),
      'favorite': item['favorite'] == true || item['favorite'] == 'true',
      'passwordHistory': passwordHistory,
    };
  }

  Map<String, dynamic> _portableAuthenticator(Map raw, int index) {
    final code = Map<String, dynamic>.from(raw);
    var secret = (code['secret'] ?? code['totp'] ?? code['otp'] ?? '')
        .toString()
        .trim();
    var issuer = (code['issuer'] ?? code['provider'] ?? 'Authenticator')
        .toString();
    var account = (code['account'] ?? code['username'] ?? code['name'] ?? '')
        .toString();
    var digits = int.tryParse((code['digits'] ?? 6).toString()) ?? 6;
    var period =
        int.tryParse((code['period'] ?? code['step'] ?? 30).toString()) ?? 30;

    // Parse provisioning URIs locally; authenticator secrets never leave the device.
    if (secret.toLowerCase().startsWith('otpauth://')) {
      final uri = Uri.tryParse(secret);
      if (uri == null || uri.scheme != 'otpauth') {
        throw const FormatException('An imported authenticator URI is invalid.');
      }
      final query = uri.queryParameters;
      final label = Uri.decodeComponent(uri.pathSegments.join('/'));
      final split = label.split(':');
      secret = query['secret'] ?? '';
      if (issuer == 'Authenticator' && query['issuer']?.isNotEmpty == true) {
        issuer = query['issuer']!;
      } else if (issuer == 'Authenticator' && split.length > 1) {
        issuer = split.first;
      }
      if (account.isEmpty) {
        account = split.length > 1 ? split.sublist(1).join(':') : label;
      }
      digits = int.tryParse(query['digits'] ?? '') ?? digits;
      period = int.tryParse(query['period'] ?? '') ?? period;
    }

    secret = secret.replaceAll(RegExp(r'[\\s=-]'), '').toUpperCase();
    if (!RegExp(r'^[A-Z2-7]{16,}$').hasMatch(secret) ||
        digits < 6 ||
        digits > 8 ||
        period < 15 ||
        period > 120) {
      throw const FormatException('An imported authenticator code is invalid.');
    }
    return {
      'id':
          'import-totp-${DateTime.now().microsecondsSinceEpoch}-$index',
      'issuer': issuer,
      'account': account,
      'secret': secret,
      'digits': digits,
      'period': period,
    };
  }

  Map<String, dynamic> _decodePortableJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is List) {
      return {
        'entries': decoded
            .asMap()
            .entries
            .map((item) => _portableEntry(item.value as Map, item.key))
            .toList(),
        'authenticatorCodes': <Map<String, dynamic>>[],
      };
    }
    if (decoded is! Map) {
      throw const FormatException('JSON export must contain an object or array.');
    }
    if (decoded['format'] == '2password-portable-export' &&
        decoded['version'] != 1) {
      throw const FormatException('Unsupported 2Password export version.');
    }
    final rawItems = decoded['items'] ?? decoded['entries'] ?? [];
    final containsPasskeys = decoded['passkeys'] is List &&
            (decoded['passkeys'] as List).isNotEmpty ||
        rawItems is List && rawItems.any((value) {
          if (value is! Map) return false;
          final login = value['login'];
          return login is Map &&
              login['fido2Credentials'] is List &&
              (login['fido2Credentials'] as List).isNotEmpty;
        });
    if (containsPasskeys) {
      throw const FormatException(
        'This export contains passkeys. Password and authenticator imports are supported, but passkey migration is not available yet.',
      );
    }

    // Aegis exports wrap their records in "db"; other common exports use
    // "items", "entries", "logins", or "services".
    final root = decoded['db'] is Map
        ? Map<String, dynamic>.from(decoded['db'] as Map)
        : Map<String, dynamic>.from(decoded);
    final entriesRaw = root['entries'] ?? root['items'] ??
        root['logins'] ?? root['services'] ?? decoded['items'] ?? [];
    final codesRaw = root['authenticatorCodes'] ?? root['authenticators'] ??
        root['totp'] ?? decoded['authenticatorCodes'] ??
        decoded['authenticators'] ?? [];
    if (entriesRaw is! List || codesRaw is! List) {
      throw const FormatException('JSON export has invalid record lists.');
    }

    final entries = <Map<String, dynamic>>[];
    final codes = <Map<String, dynamic>>[];
    for (final value in entriesRaw) {
      if (value is! Map) {
        throw const FormatException('JSON export contains an invalid record.');
      }
      final item = Map<String, dynamic>.from(value);
      final login = item['login'] is Map
          ? Map<String, dynamic>.from(item['login'] as Map)
          : <String, dynamic>{};
      final info = item['info'] is Map
          ? Map<String, dynamic>.from(item['info'] as Map)
          : <String, dynamic>{};
      final otp = item['otp'] is Map
          ? Map<String, dynamic>.from(item['otp'] as Map)
          : <String, dynamic>{};

      // Aegis and authenticator exports store TOTP records separately from
      // password records. Bitwarden stores an optional TOTP seed in login.
      final secret = info['secret'] ?? otp['secret'] ?? item['secret'] ??
          login['totp'] ?? item['totp'];
      final isAuthenticatorRecord = secret != null &&
          (item['type'] == 'totp' || item['type'] == 'authenticator' ||
           info.containsKey('secret') ||
           item['otp'] is Map || item['issuer'] != null && item['password'] == null);
      if (isAuthenticatorRecord) {
        codes.add(_portableAuthenticator({
          ...info,
          ...otp,
          'secret': secret,
          'issuer': item['issuer'] ?? info['issuer'] ?? item['name'],
          'account': item['account'] ?? item['name'] ?? item['username'],
          'digits': info['digits'] ?? otp['digits'] ?? item['digits'],
          'period': info['period'] ?? otp['period'] ?? item['period'],
        }, codes.length));
        continue;
      }

      entries.add(_portableEntry(item, entries.length));
      final loginTotp = login['totp'] ?? item['totp'];
      if (loginTotp is String && loginTotp.isNotEmpty) {
        codes.add(_portableAuthenticator({
          'secret': loginTotp,
          'issuer': item['name'] ?? item['title'] ?? 'Authenticator',
          'account': login['username'] ?? item['username'] ?? '',
        }, codes.length));
      }
    }
    for (final value in codesRaw) {
      if (value is! Map) {
        throw const FormatException('Authenticator export contains an invalid record.');
      }
      final item = Map<String, dynamic>.from(value);
      final nested = item['info'] is Map
          ? Map<String, dynamic>.from(item['info'] as Map)
          : item['otp'] is Map
              ? Map<String, dynamic>.from(item['otp'] as Map)
              : <String, dynamic>{};
      codes.add(_portableAuthenticator({
        ...item,
        ...nested,
        'secret': nested['secret'] ?? item['secret'] ?? item['totp'],
        'issuer': item['issuer'] ?? nested['issuer'] ?? item['name'],
        'account': item['account'] ?? item['username'] ?? item['name'],
      }, codes.length));
    }
    return {'entries': entries, 'authenticatorCodes': codes};
  }

  Map<String, dynamic> _decodePortableCsv(String source) {
    final rows = _parseCsv(source.replaceFirst('\uFEFF', ''));
    if (rows.length < 2)
      throw const FormatException('CSV export is empty or missing records.');
    final headers = rows.first
        .map(
          (value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_'),
        )
        .toList();
    int indexOf(List<String> aliases) {
      for (final alias in aliases) {
        final index = headers.indexOf(alias);
        if (index >= 0) return index;
      }
      return -1;
    }

    String valueAt(List<String> row, List<String> aliases) {
      final index = indexOf(aliases);
      return index >= 0 && index < row.length ? row[index] : '';
    }

    final items = <Map<String, dynamic>>[];
    final codes = <Map<String, dynamic>>[];
    for (final row in rows.skip(1)) {
      final type = valueAt(row, [
        'type',
      ]).toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
      final secret = valueAt(row, ['secret', 'totp', 'login_totp', 'otp_secret', 'otpsecret', 'otpauth', 'otpauth_url', 'otp_auth']);
      if (type == 'authenticator') {
        if (secret.isNotEmpty) {
          codes.add(
            _portableAuthenticator({
              'issuer': valueAt(row, ['issuer']),
              'account': valueAt(row, [
                'account',
                'username',
                'login_username',
              ]),
              'secret': secret,
              'digits': valueAt(row, ['digits']),
              'period': valueAt(row, ['period']),
            }, codes.length),
          );
        }
        continue;
      }
      final name = valueAt(row, ['title', 'name', 'website_name', 'login_name', 'item_name']);
      final username = valueAt(row, ['username', 'login_username', 'user', 'login', 'email', 'email_address']);
      final password = valueAt(row, ['password', 'login_password', 'pass']);
      if (name.isEmpty && username.isEmpty && password.isEmpty) {
        if (secret.isNotEmpty) {
          codes.add(
            _portableAuthenticator({
              'issuer': valueAt(row, ['issuer']),
              'account': valueAt(row, [
                'account',
                'username',
                'login_username',
              ]),
              'secret': secret,
              'digits': valueAt(row, ['digits']),
              'period': valueAt(row, ['period']),
            }, codes.length),
          );
        }
        continue;
      }
      final fields = <String, dynamic>{};
      final rawFields = valueAt(row, ['fields_json']);
      if (rawFields.isNotEmpty) {
        final parsed = jsonDecode(rawFields);
        if (parsed is! Map)
          throw const FormatException(
            'CSV fields_json must contain an object.',
          );
        fields.addAll(Map<String, dynamic>.from(parsed));
      }
      final website = valueAt(row, ['website', 'url', 'login_uri', 'uri', 'hostname', 'login_url']);
      if (website.isNotEmpty) fields['website'] = website;
      final mappedType = switch (type) {
        'securenote' => 'secureNote',
        'identity' => 'identity',
        'paymentcard' => 'paymentCard',
        _ => 'login',
      };
      items.add(
        _portableEntry({
          'type': mappedType,
          'title': name.isEmpty ? 'Imported login' : name,
          'username': username,
          'password': password,
          'notes': valueAt(row, ['notes', 'note']),
          'category': valueAt(row, ['category', 'folder']),
          'favorite': valueAt(row, ['favorite']) == 'true',
          'fields': fields,
        }, items.length),
      );
      if (secret.isNotEmpty) {
        codes.add(
          _portableAuthenticator({
            'issuer': valueAt(row, ['issuer']),
            'account': valueAt(row, ['account', 'username', 'login_username']),
            'secret': secret,
            'digits': valueAt(row, ['digits']),
            'period': valueAt(row, ['period']),
          }, codes.length),
        );
      }
    }
    return {'entries': items, 'authenticatorCodes': codes};
  }

  Future<void> importPortableData(String format, List<int> bytes) async {
    _requireUnlocked();
    if (bytes.length > 25 * 1024 * 1024) {
      throw const FormatException('Import file exceeds the 25 MB limit.');
    }
    final normalized = format.toLowerCase().replaceAll('.', '');
    late final Map<String, dynamic> decoded;
    if (normalized == 'zip') {
      final archive = ZipDecoder().decodeBytes(bytes);
      final expandedBytes = archive.files.fold<int>(
        0,
        (total, file) => total + file.size,
      );
      if (expandedBytes > 100 * 1024 * 1024) {
        throw const FormatException(
          'ZIP expands beyond the 100 MB import limit.',
        );
      }
      ArchiveFile? findFile(String extension) {
        for (final file in archive.files) {
          if (file.isFile && file.name.toLowerCase().endsWith(extension))
            return file;
        }
        return null;
      }

      final jsonFile = findFile('.json');
      final csvFile = findFile('.csv');
      if (jsonFile != null) {
        decoded = _decodePortableJson(
          utf8.decode(jsonFile.content as List<int>),
        );
      } else if (csvFile != null) {
        decoded = _decodePortableCsv(utf8.decode(csvFile.content as List<int>));
      } else {
        throw const FormatException('ZIP must contain a JSON or CSV export.');
      }
    } else if (normalized == 'json') {
      decoded = _decodePortableJson(utf8.decode(bytes));
    } else if (normalized == 'csv') {
      decoded = _decodePortableCsv(utf8.decode(bytes));
    } else {
      throw const FormatException('Choose a CSV, JSON, or ZIP file.');
    }
    await _commitMutation(() {
      entries.addAll(decoded['entries'] as List<Map<String, dynamic>>);
      authenticatorCodes.addAll(
        decoded['authenticatorCodes'] as List<Map<String, dynamic>>,
      );
    });
  }

  Future<Uint8List> exportPortableZip() async {
    final jsonBytes = utf8.encode(exportPortableJson());
    final csvBytes = utf8.encode(exportPortableCsv());
    final note = utf8.encode(
      '2Password portable export. JSON and CSV contain unencrypted credentials. Keep this ZIP private.\n',
    );
    final archive = Archive()
      ..addFile(ArchiveFile('2password.json', jsonBytes.length, jsonBytes))
      ..addFile(ArchiveFile('2password.csv', csvBytes.length, csvBytes))
      ..addFile(ArchiveFile('README.txt', note.length, note));
    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  Future<void> recoverEncryptedBackup({
    required String backup,
    required String backupPassword,
    required String newMasterPassword,
  }) async {
    if (newMasterPassword.length < 12) {
      throw ArgumentError(
        'Use at least 12 characters for the new master password.',
      );
    }
    final restored = await _decryptBackup(backup, backupPassword);
    final salt = _randomBytes(16);
    final newKey = await _derive(newMasterPassword, salt);
    final payload = utf8.encode(
      jsonEncode({
        'entries': restored['entries'],
        'deletedEntries': restored['deletedEntries'],
        'authenticatorCodes': restored['authenticatorCodes'],
        'passkeys': restored['passkeys'],
      }),
    );
    final box = await _cipher.encrypt(
      payload,
      secretKey: SecretKey(newKey),
      nonce: _cipher.newNonce(),
    );
    final envelope = jsonEncode({
      'version': _formatVersion,
      'kdf': 'argon2id',
      'memory_kib': _memoryKiB,
      'iterations': _iterations,
      'parallelism': 1,
      'salt': base64Encode(salt),
      'cipher': 'aes-256-gcm',
      'nonce': base64Encode(box.nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
    // Fail closed if the old device-bound biometric key cannot be removed.
    await _biometricStorage.delete();
    await _storage.write(envelope);
    _key = newKey;
    entries = restored['entries'] as List<Map<String, dynamic>>;
    deletedEntries = restored['deletedEntries'] as List<Map<String, dynamic>>;
    authenticatorCodes =
        restored['authenticatorCodes'] as List<Map<String, dynamic>>;
    passkeys = restored['passkeys'] as List<Map<String, dynamic>>;
    hasVault = true;
    isUnlocked = true;
    notifyListeners();
  }

  Future<void> _commitMutation(void Function() mutation) async {
    _requireUnlocked();
    final previousEntries = entries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final previousTrash = deletedEntries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final previousCodes = authenticatorCodes
        .map((code) => Map<String, dynamic>.from(code))
        .toList();
    final previousPasskeys = passkeys
        .map((passkey) => Map<String, dynamic>.from(passkey))
        .toList();
    mutation();
    try {
      await _persist();
    } catch (_) {
      entries = previousEntries;
      deletedEntries = previousTrash;
      authenticatorCodes = previousCodes;
      passkeys = previousPasskeys;
      rethrow;
    }
    notifyListeners();
  }

  Future<void> addAuthenticatorCode({
    required String issuer,
    required String account,
    required String secret,
    int digits = 6,
    int period = 30,
  }) => _commitMutation(() {
    final normalized = secret.replaceAll(RegExp(r'[\s=-]'), '').toUpperCase();
    if (normalized.length < 16 ||
        !RegExp(r'^[A-Z2-7]+$').hasMatch(normalized)) {
      throw const FormatException('Invalid Base32 secret.');
    }
    if (digits < 6 || digits > 8 || period < 15 || period > 120) {
      throw ArgumentError('Unsupported TOTP settings.');
    }
    authenticatorCodes.removeWhere((code) => code['secret'] == normalized);
    authenticatorCodes.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'issuer': issuer.trim().isEmpty ? 'Authenticator' : issuer.trim(),
      'account': account.trim(),
      'secret': normalized,
      'digits': digits,
      'period': period,
    });
  });

  Future<void> deleteAuthenticatorCode(String id) => _commitMutation(() {
    authenticatorCodes.removeWhere((code) => code['id'] == id);
  });

  Future<void> addEntry({
    required String title,
    required String username,
    required String password,
    required String notes,
    String category = 'Uncategorized',
    String type = 'login',
    Map<String, String> fields = const {},
  }) => _commitMutation(() {
    if (!const [
      'login',
      'secureNote',
      'identity',
      'paymentCard',
    ].contains(type)) {
      throw ArgumentError('Unsupported vault item type.');
    }
    entries.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'type': type,
      'fields': Map<String, String>.from(fields),
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
      'passwordHistory': <Map<String, dynamic>>[],
      'favorite': false,
    });
  });

  Future<void> updateEntry({
    required String id,
    required String title,
    required String username,
    required String password,
    required String notes,
    required String category,
    String? type,
    Map<String, String>? fields,
  }) => _commitMutation(() {
    final index = entries.indexWhere((entry) => entry['id'] == id);
    if (index < 0) throw StateError('Vault item no longer exists.');
    final nextType = type ?? entries[index]['type'] ?? 'login';
    if (!const [
      'login',
      'secureNote',
      'identity',
      'paymentCard',
    ].contains(nextType)) {
      throw ArgumentError('Unsupported vault item type.');
    }
    final current = entries[index];
    final previousPassword = current['password']?.toString() ?? '';
    final history = ((current['passwordHistory'] as List?) ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (previousPassword.isNotEmpty && previousPassword != password) {
      history.insert(0, {
        'password': previousPassword,
        'changedAt': DateTime.now().toUtc().toIso8601String(),
      });
      if (history.length > 10) history.removeRange(10, history.length);
    }
    entries[index] = {
      ...current,
      'passwordHistory': history,
      'type': nextType,
      'fields':
          fields ??
          Map<String, String>.from(
            (entries[index]['fields'] as Map?)?.map(
                  (k, v) => MapEntry(k.toString(), v.toString()),
                ) ??
                const {},
          ),
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
    };
  });

  Future<void> toggleFavorite(String id) => _commitMutation(() {
    final item = entries.firstWhere((entry) => entry['id'] == id);
    item['favorite'] = !(item['favorite'] as bool? ?? false);
  });

  Future<void> deleteEntry(String id) => deleteEntries([id]);

  Future<void> deleteEntries(Iterable<String> ids) => _commitMutation(() {
    final selectedIds = ids.toSet();
    if (selectedIds.isEmpty) return;
    final selected = entries
        .where((entry) => selectedIds.contains(entry['id']))
        .toList();
    if (selected.length != selectedIds.length) {
      throw StateError('One or more selected vault items no longer exist.');
    }
    final deletedAt = DateTime.now().toUtc().toIso8601String();
    entries.removeWhere((entry) => selectedIds.contains(entry['id']));
    for (final entry in selected.reversed) {
      deletedEntries.insert(0, {...entry, 'deletedAt': deletedAt});
    }
  });

  Future<void> setEntriesFavorite(Iterable<String> ids, bool favorite) =>
      _commitMutation(() {
        final selectedIds = ids.toSet();
        if (selectedIds.isEmpty) return;
        final selected = entries
            .where((entry) => selectedIds.contains(entry['id']))
            .toList();
        if (selected.length != selectedIds.length) {
          throw StateError('One or more selected vault items no longer exist.');
        }
        for (final entry in selected) {
          entry['favorite'] = favorite;
        }
      });

  Future<void> restoreEntry(String id) => _commitMutation(() {
    final index = deletedEntries.indexWhere((entry) => entry['id'] == id);
    if (index < 0) throw StateError('Deleted item no longer exists.');
    final restored = Map<String, dynamic>.from(deletedEntries.removeAt(index))
      ..remove('deletedAt');
    entries.insert(0, restored);
  });
  Future<void> permanentlyDeleteEntry(String id) => _commitMutation(() {
    deletedEntries.removeWhere((entry) => entry['id'] == id);
  });
  Future<void> emptyTrash() => _commitMutation(() => deletedEntries.clear());

  List<Map<String, String>> passwordMonitorFindings() {
    _requireUnlocked();
    const common = <String>{
      'password',
      'password123',
      '123456',
      '123456789',
      'qwerty',
      'qwerty123',
      'admin',
      'letmein',
      'welcome',
      'iloveyou',
      '12345678',
      'abc123',
      '111111',
      'monkey',
      'dragon',
    };
    final logins = entries
        .where(
          (e) =>
              (e['type'] == null || e['type'] == 'login') &&
              (e['password'] as String? ?? '').isNotEmpty,
        )
        .toList();
    final counts = <String, int>{};
    for (final e in logins) {
      final p = e['password'] as String;
      counts[p] = (counts[p] ?? 0) + 1;
    }
    final findings = <Map<String, String>>[];
    for (final e in logins) {
      final p = e['password'] as String,
          title = e['title']?.toString() ?? 'Untitled login';
      if (counts[p]! > 1)
        findings.add({
          'title': title,
          'kind': 'Reused password',
          'detail': 'Used by ${counts[p]} entries.',
        });
      if (p.length < 12)
        findings.add({
          'title': title,
          'kind': 'Weak password',
          'detail': 'Use at least 12 characters.',
        });
      if (common.contains(p.toLowerCase()))
        findings.add({
          'title': title,
          'kind': 'Common password',
          'detail': 'Matches a commonly known weak password.',
        });
    }
    return findings;
  }

  List<Map<String, String>> scanPasswordMonitor() {
    final findings = passwordMonitorFindings();
    recentPasswordNotifications = findings;
    notifyListeners();
    return findings;
  }

  Future<void> lock() async {
    _key = null;
    entries = [];
    deletedEntries = [];
    authenticatorCodes = [];
    passkeys = [];
    recentPasswordNotifications = [];
    isUnlocked = false;
    notifyListeners();
  }

  void _requireUnlocked() {
    if (!isUnlocked || _key == null) {
      throw StateError('Unlock the vault first.');
    }
  }
}
).hasMatch(secret) ||
        digits < 6 || digits > 8 || period < 15 || period > 120) {
      throw const FormatException('An imported authenticator code is invalid.');
    }
    return {
      'id': 'import-totp-${DateTime.now().microsecondsSinceEpoch}-$index',
      'issuer': issuer,
      'account': account,
      'secret': secret,
      'digits': digits,
      'period': period,
    };
  }

  Map<String, dynamic> _decodePortableJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is List) {
      return {
        'entries': decoded
            .asMap()
            .entries
            .map((item) => _portableEntry(item.value as Map, item.key))
            .toList(),
        'authenticatorCodes': <Map<String, dynamic>>[],
      };
    }
    if (decoded is! Map) {
      throw const FormatException(
        'JSON export must contain an object or array.',
      );
    }
    if (decoded['format'] == '2password-portable-export' &&
        decoded['version'] != 1) {
      throw const FormatException('Unsupported 2Password export version.');
    }
    final entriesRaw =
        decoded['entries'] ?? decoded['items'] ?? decoded['logins'] ?? [];
    final codesRaw =
        decoded['authenticatorCodes'] ?? decoded['authenticators'] ?? [];
    if (entriesRaw is! List || codesRaw is! List) {
      throw const FormatException('JSON export has invalid record lists.');
    }
    return {
      'entries': entriesRaw
          .asMap()
          .entries
          .map((item) => _portableEntry(item.value as Map, item.key))
          .toList(),
      'authenticatorCodes': codesRaw
          .asMap()
          .entries
          .map((item) => _portableAuthenticator(item.value as Map, item.key))
          .toList(),
    };
  }

  Map<String, dynamic> _decodePortableCsv(String source) {
    final rows = _parseCsv(source.replaceFirst('\uFEFF', ''));
    if (rows.length < 2)
      throw const FormatException('CSV export is empty or missing records.');
    final headers = rows.first
        .map(
          (value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_'),
        )
        .toList();
    int indexOf(List<String> aliases) {
      for (final alias in aliases) {
        final index = headers.indexOf(alias);
        if (index >= 0) return index;
      }
      return -1;
    }

    String valueAt(List<String> row, List<String> aliases) {
      final index = indexOf(aliases);
      return index >= 0 && index < row.length ? row[index] : '';
    }

    final items = <Map<String, dynamic>>[];
    final codes = <Map<String, dynamic>>[];
    for (final row in rows.skip(1)) {
      final type = valueAt(row, [
        'type',
      ]).toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
      final secret = valueAt(row, ['secret', 'totp', 'login_totp']);
      if (type == 'authenticator') {
        if (secret.isNotEmpty) {
          codes.add(
            _portableAuthenticator({
              'issuer': valueAt(row, ['issuer']),
              'account': valueAt(row, [
                'account',
                'username',
                'login_username',
              ]),
              'secret': secret,
              'digits': valueAt(row, ['digits']),
              'period': valueAt(row, ['period']),
            }, codes.length),
          );
        }
        continue;
      }
      final name = valueAt(row, ['title', 'name']);
      final username = valueAt(row, ['username', 'login_username', 'user']);
      final password = valueAt(row, ['password', 'login_password']);
      if (name.isEmpty && username.isEmpty && password.isEmpty) {
        if (secret.isNotEmpty) {
          codes.add(
            _portableAuthenticator({
              'issuer': valueAt(row, ['issuer']),
              'account': valueAt(row, [
                'account',
                'username',
                'login_username',
              ]),
              'secret': secret,
              'digits': valueAt(row, ['digits']),
              'period': valueAt(row, ['period']),
            }, codes.length),
          );
        }
        continue;
      }
      final fields = <String, dynamic>{};
      final rawFields = valueAt(row, ['fields_json']);
      if (rawFields.isNotEmpty) {
        final parsed = jsonDecode(rawFields);
        if (parsed is! Map)
          throw const FormatException(
            'CSV fields_json must contain an object.',
          );
        fields.addAll(Map<String, dynamic>.from(parsed));
      }
      final website = valueAt(row, ['website', 'url', 'login_uri', 'uri']);
      if (website.isNotEmpty) fields['website'] = website;
      final mappedType = switch (type) {
        'securenote' => 'secureNote',
        'identity' => 'identity',
        'paymentcard' => 'paymentCard',
        _ => 'login',
      };
      items.add(
        _portableEntry({
          'type': mappedType,
          'title': name.isEmpty ? 'Imported login' : name,
          'username': username,
          'password': password,
          'notes': valueAt(row, ['notes', 'note']),
          'category': valueAt(row, ['category', 'folder']),
          'favorite': valueAt(row, ['favorite']) == 'true',
          'fields': fields,
        }, items.length),
      );
      if (secret.isNotEmpty) {
        codes.add(
          _portableAuthenticator({
            'issuer': valueAt(row, ['issuer']),
            'account': valueAt(row, ['account', 'username', 'login_username']),
            'secret': secret,
            'digits': valueAt(row, ['digits']),
            'period': valueAt(row, ['period']),
          }, codes.length),
        );
      }
    }
    return {'entries': items, 'authenticatorCodes': codes};
  }

  Future<void> importPortableData(String format, List<int> bytes) async {
    _requireUnlocked();
    if (bytes.length > 25 * 1024 * 1024) {
      throw const FormatException('Import file exceeds the 25 MB limit.');
    }
    final normalized = format.toLowerCase().replaceAll('.', '');
    late final Map<String, dynamic> decoded;
    if (normalized == 'zip') {
      final archive = ZipDecoder().decodeBytes(bytes);
      final expandedBytes = archive.files.fold<int>(
        0,
        (total, file) => total + file.size,
      );
      if (expandedBytes > 100 * 1024 * 1024) {
        throw const FormatException(
          'ZIP expands beyond the 100 MB import limit.',
        );
      }
      ArchiveFile? findFile(String extension) {
        for (final file in archive.files) {
          if (file.isFile && file.name.toLowerCase().endsWith(extension))
            return file;
        }
        return null;
      }

      final jsonFile = findFile('.json');
      final csvFile = findFile('.csv');
      if (jsonFile != null) {
        decoded = _decodePortableJson(
          utf8.decode(jsonFile.content as List<int>),
        );
      } else if (csvFile != null) {
        decoded = _decodePortableCsv(utf8.decode(csvFile.content as List<int>));
      } else {
        throw const FormatException('ZIP must contain a JSON or CSV export.');
      }
    } else if (normalized == 'json') {
      decoded = _decodePortableJson(utf8.decode(bytes));
    } else if (normalized == 'csv') {
      decoded = _decodePortableCsv(utf8.decode(bytes));
    } else {
      throw const FormatException('Choose a CSV, JSON, or ZIP file.');
    }
    await _commitMutation(() {
      entries.addAll(decoded['entries'] as List<Map<String, dynamic>>);
      authenticatorCodes.addAll(
        decoded['authenticatorCodes'] as List<Map<String, dynamic>>,
      );
    });
  }

  Future<Uint8List> exportPortableZip() async {
    final jsonBytes = utf8.encode(exportPortableJson());
    final csvBytes = utf8.encode(exportPortableCsv());
    final note = utf8.encode(
      '2Password portable export. JSON and CSV contain unencrypted credentials. Keep this ZIP private.\n',
    );
    final archive = Archive()
      ..addFile(ArchiveFile('2password.json', jsonBytes.length, jsonBytes))
      ..addFile(ArchiveFile('2password.csv', csvBytes.length, csvBytes))
      ..addFile(ArchiveFile('README.txt', note.length, note));
    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded);
  }

  Future<void> recoverEncryptedBackup({
    required String backup,
    required String backupPassword,
    required String newMasterPassword,
  }) async {
    if (newMasterPassword.length < 12) {
      throw ArgumentError(
        'Use at least 12 characters for the new master password.',
      );
    }
    final restored = await _decryptBackup(backup, backupPassword);
    final salt = _randomBytes(16);
    final newKey = await _derive(newMasterPassword, salt);
    final payload = utf8.encode(
      jsonEncode({
        'entries': restored['entries'],
        'deletedEntries': restored['deletedEntries'],
        'authenticatorCodes': restored['authenticatorCodes'],
      }),
    );
    final box = await _cipher.encrypt(
      payload,
      secretKey: SecretKey(newKey),
      nonce: _cipher.newNonce(),
    );
    final envelope = jsonEncode({
      'version': _formatVersion,
      'kdf': 'argon2id',
      'memory_kib': _memoryKiB,
      'iterations': _iterations,
      'parallelism': 1,
      'salt': base64Encode(salt),
      'cipher': 'aes-256-gcm',
      'nonce': base64Encode(box.nonce),
      'ciphertext': base64Encode(box.cipherText),
      'mac': base64Encode(box.mac.bytes),
    });
    // Fail closed if the old device-bound biometric key cannot be removed.
    await _biometricStorage.delete();
    await _storage.write(envelope);
    _key = newKey;
    entries = restored['entries'] as List<Map<String, dynamic>>;
    deletedEntries = restored['deletedEntries'] as List<Map<String, dynamic>>;
    authenticatorCodes =
        restored['authenticatorCodes'] as List<Map<String, dynamic>>;
    hasVault = true;
    isUnlocked = true;
    notifyListeners();
  }

  Future<void> _commitMutation(void Function() mutation) async {
    _requireUnlocked();
    final previousEntries = entries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final previousTrash = deletedEntries
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
    final previousCodes = authenticatorCodes
        .map((code) => Map<String, dynamic>.from(code))
        .toList();
    mutation();
    try {
      await _persist();
    } catch (_) {
      entries = previousEntries;
      deletedEntries = previousTrash;
      authenticatorCodes = previousCodes;
      rethrow;
    }
    notifyListeners();
  }

  Future<void> addAuthenticatorCode({
    required String issuer,
    required String account,
    required String secret,
    int digits = 6,
    int period = 30,
  }) => _commitMutation(() {
    final normalized = secret.replaceAll(RegExp(r'[\s=-]'), '').toUpperCase();
    if (normalized.length < 16 ||
        !RegExp(r'^[A-Z2-7]+$').hasMatch(normalized)) {
      throw const FormatException('Invalid Base32 secret.');
    }
    if (digits < 6 || digits > 8 || period < 15 || period > 120) {
      throw ArgumentError('Unsupported TOTP settings.');
    }
    authenticatorCodes.removeWhere((code) => code['secret'] == normalized);
    authenticatorCodes.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'issuer': issuer.trim().isEmpty ? 'Authenticator' : issuer.trim(),
      'account': account.trim(),
      'secret': normalized,
      'digits': digits,
      'period': period,
    });
  });

  Future<void> deleteAuthenticatorCode(String id) => _commitMutation(() {
    authenticatorCodes.removeWhere((code) => code['id'] == id);
  });

  Future<void> addEntry({
    required String title,
    required String username,
    required String password,
    required String notes,
    String category = 'Uncategorized',
    String type = 'login',
    Map<String, String> fields = const {},
  }) => _commitMutation(() {
    if (!const [
      'login',
      'secureNote',
      'identity',
      'paymentCard',
    ].contains(type)) {
      throw ArgumentError('Unsupported vault item type.');
    }
    entries.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'type': type,
      'fields': Map<String, String>.from(fields),
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
      'passwordHistory': <Map<String, dynamic>>[],
      'favorite': false,
    });
  });

  Future<void> updateEntry({
    required String id,
    required String title,
    required String username,
    required String password,
    required String notes,
    required String category,
    String? type,
    Map<String, String>? fields,
  }) => _commitMutation(() {
    final index = entries.indexWhere((entry) => entry['id'] == id);
    if (index < 0) throw StateError('Vault item no longer exists.');
    final nextType = type ?? entries[index]['type'] ?? 'login';
    if (!const [
      'login',
      'secureNote',
      'identity',
      'paymentCard',
    ].contains(nextType)) {
      throw ArgumentError('Unsupported vault item type.');
    }
    final current = entries[index];
    final previousPassword = current['password']?.toString() ?? '';
    final history = ((current['passwordHistory'] as List?) ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    if (previousPassword.isNotEmpty && previousPassword != password) {
      history.insert(0, {
        'password': previousPassword,
        'changedAt': DateTime.now().toUtc().toIso8601String(),
      });
      if (history.length > 10) history.removeRange(10, history.length);
    }
    entries[index] = {
      ...current,
      'passwordHistory': history,
      'type': nextType,
      'fields':
          fields ??
          Map<String, String>.from(
            (entries[index]['fields'] as Map?)?.map(
                  (k, v) => MapEntry(k.toString(), v.toString()),
                ) ??
                const {},
          ),
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
    };
  });

  Future<void> toggleFavorite(String id) => _commitMutation(() {
    final item = entries.firstWhere((entry) => entry['id'] == id);
    item['favorite'] = !(item['favorite'] as bool? ?? false);
  });

  Future<void> deleteEntry(String id) => deleteEntries([id]);

  Future<void> deleteEntries(Iterable<String> ids) => _commitMutation(() {
    final selectedIds = ids.toSet();
    if (selectedIds.isEmpty) return;
    final selected = entries
        .where((entry) => selectedIds.contains(entry['id']))
        .toList();
    if (selected.length != selectedIds.length) {
      throw StateError('One or more selected vault items no longer exist.');
    }
    final deletedAt = DateTime.now().toUtc().toIso8601String();
    entries.removeWhere((entry) => selectedIds.contains(entry['id']));
    for (final entry in selected.reversed) {
      deletedEntries.insert(0, {...entry, 'deletedAt': deletedAt});
    }
  });

  Future<void> setEntriesFavorite(Iterable<String> ids, bool favorite) =>
      _commitMutation(() {
        final selectedIds = ids.toSet();
        if (selectedIds.isEmpty) return;
        final selected = entries
            .where((entry) => selectedIds.contains(entry['id']))
            .toList();
        if (selected.length != selectedIds.length) {
          throw StateError('One or more selected vault items no longer exist.');
        }
        for (final entry in selected) {
          entry['favorite'] = favorite;
        }
      });

  Future<void> restoreEntry(String id) => _commitMutation(() {
    final index = deletedEntries.indexWhere((entry) => entry['id'] == id);
    if (index < 0) throw StateError('Deleted item no longer exists.');
    final restored = Map<String, dynamic>.from(deletedEntries.removeAt(index))
      ..remove('deletedAt');
    entries.insert(0, restored);
  });
  Future<void> permanentlyDeleteEntry(String id) => _commitMutation(() {
    deletedEntries.removeWhere((entry) => entry['id'] == id);
  });
  Future<void> emptyTrash() => _commitMutation(() => deletedEntries.clear());

  List<Map<String, String>> passwordMonitorFindings() {
    _requireUnlocked();
    const common = <String>{
      'password',
      'password123',
      '123456',
      '123456789',
      'qwerty',
      'qwerty123',
      'admin',
      'letmein',
      'welcome',
      'iloveyou',
      '12345678',
      'abc123',
      '111111',
      'monkey',
      'dragon',
    };
    final logins = entries
        .where(
          (e) =>
              (e['type'] == null || e['type'] == 'login') &&
              (e['password'] as String? ?? '').isNotEmpty,
        )
        .toList();
    final counts = <String, int>{};
    for (final e in logins) {
      final p = e['password'] as String;
      counts[p] = (counts[p] ?? 0) + 1;
    }
    final findings = <Map<String, String>>[];
    for (final e in logins) {
      final p = e['password'] as String,
          title = e['title']?.toString() ?? 'Untitled login';
      if (counts[p]! > 1)
        findings.add({
          'title': title,
          'kind': 'Reused password',
          'detail': 'Used by ${counts[p]} entries.',
        });
      if (p.length < 12)
        findings.add({
          'title': title,
          'kind': 'Weak password',
          'detail': 'Use at least 12 characters.',
        });
      if (common.contains(p.toLowerCase()))
        findings.add({
          'title': title,
          'kind': 'Common password',
          'detail': 'Matches a commonly known weak password.',
        });
    }
    return findings;
  }

  List<Map<String, String>> scanPasswordMonitor() {
    final findings = passwordMonitorFindings();
    recentPasswordNotifications = findings;
    notifyListeners();
    return findings;
  }

  Future<void> lock() async {
    _key = null;
    entries = [];
    deletedEntries = [];
    authenticatorCodes = [];
    recentPasswordNotifications = [];
    isUnlocked = false;
    notifyListeners();
  }

  void _requireUnlocked() {
    if (!isUnlocked || _key == null) {
      throw StateError('Unlock the vault first.');
    }
  }
}
