/// Form validators. Each returns an error message, or null when valid
/// (that's the contract `TextFormField.validator` expects).
///
/// Keeping them here (not inside screens) separates logic from UI and lets
/// Login, Register and Update Profile share the same rules.
class Validators {
  Validators._();

  static final RegExp _email = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
  static final RegExp _phone = RegExp(r'^\+?[0-9]{10,15}$');

  static String? required(String? value, {String field = 'This field'}) {
    if (value == null || value.trim().isEmpty) return '$field is required';
    return null;
  }

  static String? name(String? value) {
    final error = required(value, field: 'Name');
    if (error != null) return error;
    if (value!.trim().length < 3) return 'Name must be at least 3 characters';
    return null;
  }

  static String? email(String? value) {
    final error = required(value, field: 'Email');
    if (error != null) return error;
    if (!_email.hasMatch(value!.trim())) return 'Enter a valid email';
    return null;
  }

  static String? password(String? value) {
    final error = required(value, field: 'Password');
    if (error != null) return error;
    if (value!.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    final error = required(value, field: 'Confirm password');
    if (error != null) return error;
    if (value != password) return 'Passwords do not match';
    return null;
  }

  /// Required phone number (Register).
  static String? phone(String? value) {
    final error = required(value, field: 'Phone number');
    if (error != null) return error;
    return optionalPhone(value);
  }

  /// Optional phone number (Edit Profile): empty is allowed, so users
  /// (e.g. Google users) can save without one; anything typed must still
  /// be a valid number. Not verified by SMS.
  static String? optionalPhone(String? value) {
    final phone = (value ?? '').replaceAll(' ', '');
    if (phone.isEmpty) return null;
    if (!_phone.hasMatch(phone)) return 'Enter a valid phone number';
    return null;
  }
}
