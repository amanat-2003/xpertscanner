/// Validation helpers for auth forms — keep deliberately simple.
class AuthValidators {
  AuthValidators._();

  static final RegExp _emailRegex =
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Enter your email.';
    if (!_emailRegex.hasMatch(v)) return 'Enter a valid email.';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.length < 6) return 'Password must be at least 6 characters.';
    return null;
  }

  static String? required(String? value, {String label = 'This field'}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return '$label is required.';
    return null;
  }
}
