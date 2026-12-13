import 'dart:convert';

import 'package:flutter/services.dart';

/// Native iOS bridge used by the app and the future Credential Provider
/// extension. Only the encrypted vault envelope is stored in the App Group.
class IOSSharedVault {
  IOSSharedVault._();

  static const MethodChannel _channel =
      MethodChannel('com.two.password.app/shared_vault');

  static Future<String?> readEncryptedVault() =>
      _channel.invokeMethod<String>('readVault');

  static Future<void> writeEncryptedVault(String value) =>
      _channel.invokeMethod<void>('writeVault', {'value': value});

  static Future<void> deleteEncryptedVault() =>
      _channel.invokeMethod<void>('deleteVault');

  /// Stores the 256-bit data-encryption key in the shared Keychain.
  /// Native access control requires user presence every time the extension
  /// reads it. This is deliberately separate from the encrypted vault file.
  static Future<void> storeProtectedVaultKey(List<int> key) {
    if (key.length != 32) {
      throw ArgumentError.value(key.length, 'key', 'Expected 32 bytes.');
    }
    return _channel.invokeMethod<void>(
      'storeVaultKey',
      {'key': base64Encode(key)},
    );
  }

  static Future<String?> readProtectedVaultKey() =>
      _channel.invokeMethod<String>('readVaultKey');

  static Future<void> deleteProtectedVaultKey() =>
      _channel.invokeMethod<void>('deleteVaultKey');
}
