import Flutter
import Foundation
import LocalAuthentication
import Security

/// Shares only the already-encrypted vault envelope through the App Group.
/// The vault key is kept separately in the shared Keychain and protected by
/// user presence (biometrics or device passcode).
final class SharedVaultPlugin: NSObject, FlutterPlugin {
  private static let channelName = "com.two.password.app/shared_vault"
  private static let appGroup = "group.com.two.password.app"
  private static let keychainService = "com.two.password.app.shared-vault"
  private static let keychainAccount = "vault-key-v1"
  private static let vaultFilename = "vault.enc"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = SharedVaultPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "readVault":
      do {
        guard let url = sharedVaultURL() else {
          result(nil)
          return
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
          result(nil)
          return
        }
        let data = try Data(contentsOf: url)
        result(String(data: data, encoding: .utf8))
      } catch {
        result(FlutterError(code: "SHARED_VAULT_READ", message: error.localizedDescription, details: nil))
      }

    case "writeVault":
      guard
        let args = call.arguments as? [String: Any],
        let value = args["value"] as? String,
        let data = value.data(using: .utf8),
        let url = sharedVaultURL()
      else {
        result(FlutterError(code: "SHARED_VAULT_UNAVAILABLE", message: "The 2Password App Group container is unavailable. Register group.com.two.password.app for this Apple Developer team.", details: nil))
        return
      }
      do {
        try FileManager.default.createDirectory(
          at: url.deletingLastPathComponent(),
          withIntermediateDirectories: true
        )
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        result(nil)
      } catch {
        result(FlutterError(code: "SHARED_VAULT_WRITE", message: error.localizedDescription, details: nil))
      }

    case "deleteVault":
      do {
        if let url = sharedVaultURL(), FileManager.default.fileExists(atPath: url.path) {
          try FileManager.default.removeItem(at: url)
        }
        result(nil)
      } catch {
        result(FlutterError(code: "SHARED_VAULT_DELETE", message: error.localizedDescription, details: nil))
      }

    case "storeVaultKey":
      guard
        let args = call.arguments as? [String: Any],
        let encoded = args["key"] as? String,
        let data = Data(base64Encoded: encoded),
        data.count == 32
      else {
        result(FlutterError(code: "INVALID_VAULT_KEY", message: "Expected a 32-byte vault key.", details: nil))
        return
      }
      let status = storeProtectedKey(data)
      if status == errSecSuccess {
        result(nil)
      } else {
        result(FlutterError(code: "SHARED_KEYCHAIN_WRITE", message: "Unable to store the protected vault key (Keychain status \(status)). Check the App Group entitlement and provisioning profile.", details: status))
      }

    case "readVaultKey":
      let context = LAContext()
      context.localizedReason = "Unlock 2Password to autofill a saved credential"
      let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: Self.keychainService,
        kSecAttrAccount as String: Self.keychainAccount,
        kSecAttrAccessGroup as String: Self.appGroup,
        kSecReturnData as String: true,
        kSecMatchLimit as String: kSecMatchLimitOne,
        kSecUseAuthenticationContext as String: context,
        kSecUseOperationPrompt as String: "Authenticate to access your 2Password vault"
      ]
      var item: CFTypeRef?
      let status = SecItemCopyMatching(query as CFDictionary, &item)
      if status == errSecSuccess, let data = item as? Data {
        result(data.base64EncodedString())
      } else if status == errSecItemNotFound {
        result(nil)
      } else {
        result(FlutterError(code: "SHARED_KEYCHAIN_READ", message: "Unable to access the protected vault key (Keychain status \(status)).", details: status))
      }

    case "deleteVaultKey":
      let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: Self.keychainService,
        kSecAttrAccount as String: Self.keychainAccount,
        kSecAttrAccessGroup as String: Self.appGroup
      ]
      let status = SecItemDelete(query as CFDictionary)
      if status == errSecSuccess || status == errSecItemNotFound {
        result(nil)
      } else {
        result(FlutterError(code: "SHARED_KEYCHAIN_DELETE", message: "Unable to remove the shared vault key (Keychain status \(status)).", details: status))
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func sharedVaultURL() -> URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup)?
      .appendingPathComponent(Self.vaultFilename, isDirectory: false)
  }

  /// Existing entries are replaced without weakening their access-control ACL.
  private func storeProtectedKey(_ data: Data) -> OSStatus {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Self.keychainService,
      kSecAttrAccount as String: Self.keychainAccount,
      kSecAttrAccessGroup as String: Self.appGroup
    ]
    let update: [String: Any] = [kSecValueData as String: data]
    let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
    if updateStatus == errSecSuccess {
      return updateStatus
    }
    guard updateStatus == errSecItemNotFound else {
      return updateStatus
    }

    var accessError: Unmanaged<CFError>?
    guard let access = SecAccessControlCreateWithFlags(
      kCFAllocatorDefault,
      kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
      [.userPresence],
      &accessError
    ) else {
      return errSecParam
    }

    var attributes = query
    attributes[kSecValueData as String] = data
    attributes[kSecAttrAccessControl as String] = access
    return SecItemAdd(attributes as CFDictionary, nil)
  }
}
