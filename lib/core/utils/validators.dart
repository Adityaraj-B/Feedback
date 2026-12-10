/// Pure validation rules shared by the form BLoC and tests.
/// Each returns `null` when valid, otherwise a user-facing message.
abstract final class Validators {
  static final _email = RegExp(r'^[\w.+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$');

  static String? name(String v) {
    final s = v.trim();
    if (s.isEmpty) return 'Please enter a name';
    if (s.length < 2) return 'Name is too short';
    return null;
  }

  static String? email(String v) {
    final s = v.trim();
    if (s.isEmpty) return 'Please enter an email';
    if (!_email.hasMatch(s)) return 'Enter a valid email address';
    return null;
  }

  static String? phone(String v) {
    final s = v.trim();
    if (s.isEmpty) return 'Please enter a contact number';
    if (!RegExp(r'^\+?[\d\s\-()]+$').hasMatch(s)) return 'Only digits, spaces, + - ( )';
    final digits = s.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7 || digits.length > 15) return 'Enter 7 to 15 digits';
    return null;
  }

  static const titleMin = 5;
  static const descriptionMin = 20;
  static const descriptionMax = 2000;

  static String? title(String v) {
    final s = v.trim();
    if (s.isEmpty) return 'Give the issue a short title';
    if (s.length < titleMin) return 'At least $titleMin characters';
    return null;
  }

  static String? description(String v) {
    final s = v.trim();
    if (s.isEmpty) return 'Describe what happened';
    if (s.length < descriptionMin) return 'Add a bit more detail (min $descriptionMin characters)';
    if (s.length > descriptionMax) return 'Keep it under $descriptionMax characters';
    return null;
  }

  /// `jane.doe@gmail.com` -> `ja•••@gmail.com`
  static String maskEmail(String email) {
    final at = email.indexOf('@');
    if (at <= 0) return email;
    final local = email.substring(0, at);
    final visible = local.length <= 2 ? local.substring(0, 1) : local.substring(0, 2);
    return '$visible•••${email.substring(at)}';
  }
}
