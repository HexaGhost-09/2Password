import Foundation
import LocalAuthentication
import Security

/// Native storage contract shared by the iOS app and Credential Provider target.
/// Only ciphertext enters the App Group container; the data key stays in the
/// shared Keychain behind a user-presence access-control policy.
enum SharedVaultStore {
  static let appGroup = "group.com.two.password.app"
  private static let keychainService = "com.two.password.app.shared-vault"
  private static let keychainAccount = "vault-key-v1"
  private static let vaultFilename = "vault.enc"

  static func readEncryptedVault() throws -> String? {
    guard let url = vaultURL(),
          FileManager.default.fileExists(atPath: url.path) else {
      return nil
    }
    let data = try Data(contentsOf: url)
    guard let value = String(data: data, encoding: .utf8) else {
      throw NSError(domain: "2Password.SharedVault", code: 1)
    }
    return value
  }

  static func writeEncryptedVault(_ value: String) throws {
    guard let url = vaultURL(), let data = value.data(using: .utf8) else {
      throw NSError(
        domain: "2Password.SharedVault",
        code: 2,
        userInfo: [NSLocalizedDescriptionKey: "The App Group container is unavailable. Register group.com.two.password.app for this Apple Developer team."]
      )
    }
    try FileManager.default.createDirectory(
      at: url.deletingLastPathComponent(),
      withIntermediateDirectories: true
    )
    try data.write(to: url, options: [.atomic, .completeFileProtection])
  }

  static func deleteEncryptedVault() throws {
    guard let url = vaultURL(),
          FileManager.default.fileExists(atPath: url.path) else {
      return
    }
    try FileManager.default.removeItem(at: url)
  }

  static func storeProtectedKey(_ data: Data) -> OSStatus {
    guard data.count == 32 else { return errSecParam }
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: keychainAccount,
      kSecAttrAccessGroup as String: appGroup
    ]
    let update = [kSecValueData as String: data]
    // Updating an existing user-presence-protected item must carry an
    // authentication context too; otherwise Security may reject the update.
    let updateContext = LAContext()
    var updateQuery = query
    updateQuery[kSecUseAuthenticationContext as String] = updateContext
    updateQuery[kSecUseOperationPrompt as String] = "Confirm to refresh the 2Password shared vault key"
    let updateStatus = SecItemUpdate(updateQuery as CFDictionary, update as CFDictionary)
    if updateStatus == errSecSuccess { return updateStatus }
    guard updateStatus == errSecItemNotFound else { return updateStatus }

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

  /// Returns nil only when no shared vault key exists. Other Keychain failures
  /// are thrown so callers cannot silently treat an authentication failure as
  /// an empty vault.
  static func readProtectedKey(prompt: String) throws -> Data? {
    let context = LAContext()
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: keychainAccount,
      kSecAttrAccessGroup as String: appGroup,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
      kSecUseAuthenticationContext as String: context,
      kSecUseOperationPrompt as String: prompt
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecSuccess, let data = item as? Data {
      return data
    }
    if status == errSecItemNotFound { return nil }
    throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
  }

  static func deleteProtectedKey() -> OSStatus {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: keychainAccount,
      kSecAttrAccessGroup as String: appGroup
    ]
    let status = SecItemDelete(query as CFDictionary)
    return status == errSecItemNotFound ? errSecSuccess : status
  }

  private static func vaultURL() -> URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
      .appendingPathComponent(vaultFilename, isDirectory: false)
  }
}
