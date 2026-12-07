class PasswordStrengthResult {
  const PasswordStrengthResult({
    required this.score,
    required this.label,
    required this.advice,
  });
  final int score;
  final String label;
  final String advice;
  double get progress => score / 4;
}

/// Local heuristic only; it is not a breach check or a substitute for zxcvbn.
PasswordStrengthResult assessPasswordStrength(String password) {
  if (password.isEmpty) {
    return const PasswordStrengthResult(
      score: 0,
      label: 'Not set',
      advice: 'Enter a password to see a local strength estimate.',
    );
  }
  final normalized = password.toLowerCase();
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
  const sequences = <String>['123456', 'abcdef', 'qwerty', 'asdfgh', '987654'];
  final hasCommonPattern =
      common.contains(normalized) ||
      RegExp(r'^(.)\1{3,}$').hasMatch(password) ||
      sequences.any(normalized.contains);
  var score = password.length >= 20
      ? 4
      : password.length >= 16
      ? 3
      : password.length >= 12
      ? 2
      : password.length >= 8
      ? 1
      : 0;
  final groups = <RegExp>[
    RegExp(r'[a-z]'),
    RegExp(r'[A-Z]'),
    RegExp(r'[0-9]'),
    RegExp(r'[^a-zA-Z0-9]'),
  ].where((pattern) => pattern.hasMatch(password)).length;
  if (groups >= 2) score++;
  if (groups >= 3) score++;
  if (groups == 4) score++;
  if (hasCommonPattern) score = 0;
  score = score.clamp(0, 4).toInt();
  final label = switch (score) {
    0 => 'Very weak',
    1 => 'Weak',
    2 => 'Fair',
    3 => 'Strong',
    _ => 'Very strong',
  };
  final advice = hasCommonPattern
      ? 'Avoid common passwords, repeated characters, and predictable sequences.'
      : password.length < 12
      ? 'Use at least 12 characters; a longer unique passphrase is better.'
      : groups < 3
      ? 'Add more character variety, and never reuse this password.'
      : score < 3
      ? 'Try a longer, less predictable password.'
      : 'Good estimate. Keep it unique for this account.';
  return PasswordStrengthResult(score: score, label: label, advice: advice);
}
