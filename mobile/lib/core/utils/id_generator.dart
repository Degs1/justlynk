import 'dart:math';

/// Generates readable IDs and base62 credentials matching `PRD.md` v1.1 & `AGENTS.md`:
/// - Resource IDs: `prj_`, `dev_`, `var_`
/// - Project Key: `jk_prj_<32-char-base62>`
/// - Device Secret: `jk_dev_<32-char-base62>`
abstract final class IdGenerator {
  static const String _base62 =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  static const String _lowerAlnum = '0123456789abcdefghijklmnopqrstuvwxyz';
  static final Random _random = Random.secure();

  static String shortId(String prefix, {int length = 7}) {
    final buf = StringBuffer('${prefix}_');
    for (var i = 0; i < length; i++) {
      buf.write(_lowerAlnum[_random.nextInt(_lowerAlnum.length)]);
    }
    return buf.toString();
  }

  static String secretToken(String prefix, {int length = 32}) {
    final buf = StringBuffer('${prefix}_');
    for (var i = 0; i < length; i++) {
      buf.write(_base62[_random.nextInt(_base62.length)]);
    }
    return buf.toString();
  }

  static String last4(String secret) {
    if (secret.length <= 4) return secret;
    return secret.substring(secret.length - 4);
  }
}
