import 'package:otp/otp.dart';

class ParsedOtpAuth {
  const ParsedOtpAuth({
    required this.secret,
    required this.issuer,
    required this.account,
    this.digits = 6,
    this.period = 30,
  });
  final String secret;
  final String issuer;
  final String account;
  final int digits;
  final int period;
}

/// RFC 6238 TOTP helpers. Secrets are expected to live inside the encrypted
/// vault; this class deliberately has no persistence of its own.
class TotpService {
  static String normalizeSecret(String input) {
    final secret = input.replaceAll(RegExp(r'[\s=-]'), '').toUpperCase();
    if (secret.length < 16 || !RegExp(r'^[A-Z2-7]+$').hasMatch(secret)) {
      throw const FormatException(
        'Enter a valid Base32 secret (at least 16 characters).',
      );
    }
    return secret;
  }

  static ParsedOtpAuth parseUri(String input) {
    final uri = Uri.tryParse(input.trim());
    if (uri == null || uri.scheme != 'otpauth' || uri.host != 'totp') {
      throw const FormatException('This is not a valid TOTP QR code.');
    }
    final secret = normalizeSecret(uri.queryParameters['secret'] ?? '');
    final label = Uri.decodeComponent(uri.pathSegments.join('/'));
    final parts = label.split(':');
    final issuer =
        uri.queryParameters['issuer'] ?? (parts.length > 1 ? parts.first : '');
    final account = parts.length > 1 ? parts.sublist(1).join(':') : label;
    final algorithm = (uri.queryParameters['algorithm'] ?? 'SHA1')
        .toUpperCase();
    if (algorithm != 'SHA1')
      throw const FormatException('Only SHA1 TOTP codes are supported.');
    final digits = int.tryParse(uri.queryParameters['digits'] ?? '6') ?? 6;
    final period = int.tryParse(uri.queryParameters['period'] ?? '30') ?? 30;
    if (digits < 6 || digits > 8 || period < 15 || period > 120)
      throw const FormatException('Unsupported TOTP settings.');
    return ParsedOtpAuth(
      secret: secret,
      issuer: issuer,
      account: account,
      digits: digits,
      period: period,
    );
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
