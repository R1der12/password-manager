import 'dart:math';

class PasswordGenerator {
  static const _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _digits = '0123456789';
  static const _symbols = '!@#\$%^&*()-_=+[]{}|;:,.<>?';

  String generate({
    int length = 16,
    bool useLower = true,
    bool useUpper = true,
    bool useDigits = true,
    bool useSymbols = true,
  }) {
    final pool = StringBuffer();
    if (useLower) pool.write(_lower);
    if (useUpper) pool.write(_upper);
    if (useDigits) pool.write(_digits);
    if (useSymbols) pool.write(_symbols);

    final chars = pool.toString();
    if (chars.isEmpty) return '';

    final rng = Random.secure();
    return List.generate(length, (_) => chars[rng.nextInt(chars.length)])
        .join();
  }
}
