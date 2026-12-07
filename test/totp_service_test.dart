import 'package:flutter_test/flutter_test.dart';
import 'package:app/totp_service.dart';

void main() {
  test('generates RFC 6238 SHA-1 test vector', () {
    final time = DateTime.fromMillisecondsSinceEpoch(59000, isUtc: true);
    expect(
      TotpService.generate(
        'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
        at: time,
        digits: 8,
      ),
      '94287082',
    );
  });

  test('normalizes Base32 secrets and rejects malformed values', () {
    expect(
      TotpService.normalizeSecret('gezd gnbv gy3t qojq gezdgnbvgy3tqojq'),
      'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ',
    );
    expect(
      () => TotpService.normalizeSecret('not-a-secret'),
      throwsFormatException,
    );
  });

  test('parses standard otpauth provisioning URIs', () {
    final parsed = TotpService.parseUri(
      'otpauth://totp/GitHub:rasel%40mail.com?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=GitHub&algorithm=SHA1&digits=6&period=30',
    );
    expect(parsed.issuer, 'GitHub');
    expect(parsed.account, 'rasel@mail.com');
    expect(parsed.secret, 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ');
    expect(
      () => TotpService.parseUri('https://example.com'),
      throwsFormatException,
    );
  });

  test('calculates the TOTP countdown within a 30 second window', () {
    expect(
      TotpService.secondsRemaining(
        at: DateTime.fromMillisecondsSinceEpoch(59000, isUtc: true),
      ),
      1,
    );
  });
}
