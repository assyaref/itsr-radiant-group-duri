import 'validators.dart';

/// Builds the credential text an administrator shares with a user (copy /
/// email). Pure and unit-tested; contains no I/O.
class CredentialShare {
  CredentialShare._();

  static final RegExp _pin = RegExp(r'^\d{4,5}$');

  /// Whether [password] satisfies the backend new-password policy
  /// (4–5 digit PIN, or 6–128 characters) — mirrors
  /// `newPasswordError` in supabase/functions/_shared/password.ts.
  static bool isUsablePassword(String password) {
    if (_pin.hasMatch(password)) return true;
    return password.length >= 6 && password.length <= 128;
  }

  /// A freshly created/reset user may keep an admin-chosen password; for an
  /// existing user the initial password is their employee number (which the
  /// user can change themselves after login) — usable only when the employee
  /// number itself satisfies the password policy.
  static bool initialPasswordUsable(String employeeNumber) =>
      Validators.newPassword(employeeNumber) == null &&
      isUsablePassword(employeeNumber);

  static String build({
    required String fullName,
    required String employeeNumber,
    required String password,
    String? appBaseUrl,
  }) {
    final name = fullName.trim();
    final url = (appBaseUrl ?? '').trim().replaceAll(RegExp(r'/+$'), '');
    return [
      if (name.isNotEmpty) 'Halo $name,',
      if (name.isNotEmpty) '',
      'Berikut kredensial login aplikasi ITSR Radiant Group Duri:',
      if (url.isNotEmpty) 'Login: $url',
      'Employee Number: $employeeNumber',
      'Password: $password',
      '',
      'Silakan login dan segera ganti password Anda demi keamanan.',
    ].join('\n');
  }
}
