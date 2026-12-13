import Flutter
import Foundation
import Security

/// Flutter bridge for the Runner app. The pure Swift SharedVaultStore is also
/// compiled into the native Credential Provider extension target.
final class SharedVaultPlugin: NSObject, FlutterPlugin {
  private static let channelName = "com.two.password.app/shared_vault"

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(SharedVaultPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "readVault":
      do {
        result(try SharedVaultStore.readEncryptedVault())
      } catch {
        result(FlutterError(code: "SHARED_VAULT_READ", message: error.localizedDescription, details: nil))
      }

    case "writeVault":
      guard
        let args = call.arguments as? [String: Any],
        let value = args["value"] as? String
      else {
        result(FlutterError(code: "INVALID_VAULT_DATA", message: "Encrypted vault data is required.", details: nil))
        return
      }
      do {
        try SharedVaultStore.writeEncryptedVault(value)
        result(nil)
      } catch {
        result(FlutterError(code: "SHARED_VAULT_WRITE", message: error.localizedDescription, details: nil))
      }

    case "deleteVault":
      do {
        try SharedVaultStore.deleteEncryptedVault()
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
      let status = SharedVaultStore.storeProtectedKey(data)
      if status == errSecSuccess {
        result(nil)
      } else {
        result(FlutterError(code: "SHARED_KEYCHAIN_WRITE", message: "Unable to store the protected vault key (Keychain status \(status)). Check the App Group entitlement and provisioning profile.", details: status))
      }

    case "readVaultKey":
      do {
        let key = try SharedVaultStore.readProtectedKey(
          prompt: "Authenticate to access your 2Password vault"
        )
        result(key?.base64EncodedString())
      } catch {
        result(FlutterError(code: "SHARED_KEYCHAIN_READ", message: error.localizedDescription, details: nil))
      }

    case "deleteVaultKey":
      let status = SharedVaultStore.deleteProtectedKey()
      if status == errSecSuccess {
        result(nil)
      } else {
        result(FlutterError(code: "SHARED_KEYCHAIN_DELETE", message: "Unable to remove the shared vault key (Keychain status \(status)).", details: status))
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
