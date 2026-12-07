import 'package:otp/otp.dart';

/// RFC 6238 TOTP helpers. Secrets are expected to live inside the encrypted
/// vault; this class deliberately has no persistence of its own.
class TotpService {
  static String normalizeSecret(String input) {
    final secret = input.replaceAll(RegExp(r'[\\s=-]'), '').toUpperCase();
    if (secret.length < 16 ||
        !RegExp(r'^[A-Z2-7]+$').hasMatch(secret)) {
      throw const FormatException('Enter a valid Base32 secret (at least 16 characters).');
    }
    return secret;
  }

  static String generate(
    String input, {
    DateTime? at,
    int digits = 6,
    int period = 30,
  }) {
    if (digits < 6 || digits > 8 || period < 15 || period > 120) {
      throw ArgumentError('Unsupported TOTP settings.');
    }
    final secret = normalizeSecret(input);
    final timestamp = (at ?? DateTime.now()).millisecondsSinceEpoch;
    return OTP.generateTOTPCodeString(
      secret,
      timestamp,
      length: digits,
      interval: period,
      algorithm: Algorithm.SHA1,
      isGoogle: true,
    );
  }

  static int secondsRemaining({DateTime? at, int period = 30}) {
    final seconds = (at ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    return period - (seconds % period);
  }
}
