import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract interface class VaultStorage {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class SecureVaultStorage implements VaultStorage {
  SecureVaultStorage() : _storage = const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  static const _key = '2password.encrypted.vault.v1';

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _key);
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
    int memoryKiB = _argonMemory,
    int iterations = _argonIterations,
  })  : _storage = storage ?? SecureVaultStorage(),
        _memoryKiB = memoryKiB,
        _iterations = iterations,
        _kdf = Argon2id(
          memory: memoryKiB,
          parallelism: 1,
          iterations: iterations,
          hashLength: 32,
        );

  final VaultStorage _storage;
  static const _formatVersion = 1;
  static const _argonMemory = 19456;
  static const _argonIterations = 2;
  final int _memoryKiB;
  final int _iterations;
  final Argon2id _kdf;
  final _cipher = AesGcm.with256bits();

  bool isReady = false;
  bool hasVault = false;
  bool isUnlocked = false;
  List<Map<String, dynamic>> entries = [];
  List<int>? _key;

  Future<void> initialize() async {
    hasVault = await _storage.read() != null;
    isReady = true;
    notifyListeners();
  }

  Future<void> createVault(String password) async {
    if (password.length < 12) {
      throw ArgumentError('Use at least 12 characters for your master password.');
    }
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    _key = await _derive(password, salt);
    entries = [];
    hasVault = true;
    isUnlocked = true;
    await _persist(salt);
    notifyListeners();
  }

  Future<bool> unlock(String password) async {
    final raw = await _storage.read();
    if (raw == null) return false;
    try {
      final envelope = jsonDecode(raw) as Map<String, dynamic>;
      if (envelope['version'] != _formatVersion) {
        throw const FormatException('Unsupported vault format.');
      }
      final salt = base64Decode(envelope['salt'] as String);
      final nonce = base64Decode(envelope['nonce'] as String);
      final cipherText = base64Decode(envelope['ciphertext'] as String);
      final mac = base64Decode(envelope['mac'] as String);
      final key = await _derive(password, salt);
      final clear = await _cipher.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: Mac(mac)),
        secretKey: SecretKey(key),
      );
      final decoded = jsonDecode(utf8.decode(clear)) as List<dynamic>;
      _key = key;
      entries = decoded.map((item) {
        final entry = Map<String, dynamic>.from(item as Map);
        entry['category'] = (entry['category'] as String?) ?? 'Uncategorized';
        return entry;
      }).toList();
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
    final key = await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
    return key.extractBytes();
  }

  Future<void> _persist([List<int>? existingSalt]) async {
    final key = _key;
    if (key == null) throw StateError('Vault is locked.');
    final current = await _storage.read();
    final salt = existingSalt ??
        (current == null
            ? List<int>.generate(16, (_) => Random.secure().nextInt(256))
            : base64Decode((jsonDecode(current) as Map<String, dynamic>)['salt'] as String));
    final nonce = _cipher.newNonce();
    final box = await _cipher.encrypt(
      utf8.encode(jsonEncode(entries)),
      secretKey: SecretKey(key),
      nonce: nonce,
    );
    await _storage.write(jsonEncode({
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
    }));
  }

  Future<void> addEntry({
    required String title,
    required String username,
    required String password,
    required String notes,
    String category = 'Uncategorized',
  }) async {
    _requireUnlocked();
    entries.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
      'favorite': false,
    });
    await _persist();
    notifyListeners();
  }

  Future<void> updateEntry({
    required String id,
    required String title,
    required String username,
    required String password,
    required String notes,
    required String category,
  }) async {
    _requireUnlocked();
    final index = entries.indexWhere((entry) => entry['id'] == id);
    if (index < 0) throw StateError('Login entry no longer exists.');
    entries[index] = {
      ...entries[index],
      'title': title,
      'username': username,
      'password': password,
      'notes': notes,
      'category': category.trim().isEmpty ? 'Uncategorized' : category.trim(),
    };
    await _persist();
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    _requireUnlocked();
    final item = entries.firstWhere((entry) => entry['id'] == id);
    item['favorite'] = !(item['favorite'] as bool? ?? false);
    await _persist();
    notifyListeners();
  }

  Future<void> deleteEntry(String id) async {
    _requireUnlocked();
    entries.removeWhere((entry) => entry['id'] == id);
    await _persist();
    notifyListeners();
  }

  Future<void> lock() async {
    _key = null;
    entries = [];
    isUnlocked = false;
    notifyListeners();
  }

  void _requireUnlocked() {
    if (!isUnlocked || _key == null) throw StateError('Unlock the vault first.');
  }
}
