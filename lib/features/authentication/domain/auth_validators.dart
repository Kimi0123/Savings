/// Pure Dart validation routines for authentication input fields.
library;

/// Namespace class providing static validation methods for authentication inputs.
abstract final class AuthValidators {
  /// Validates an email input string.
  ///
  /// Returns an error message if empty, exceeds 254 characters, or does not
  /// match the standard email address pattern, otherwise null.
  static String? validateEmail(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Enter your email';
    }
    if (trimmed.length > 254) {
      return 'Enter a valid email address';
    }
    final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Validates a password input on the login form.
  ///
  /// Does not enforce strength requirements at login time. Returns an error message
  /// if empty, otherwise null.
  static String? validateLoginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Enter your password';
    }
    return null;
  }

  /// Validates a user display name input.
  ///
  /// Requires between 2 and 60 characters after trimming. Returns an error message
  /// if invalid, otherwise null.
  static String? validateName(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Enter your name';
    }
    if (trimmed.length < 2 || trimmed.length > 60) {
      return 'Name must be 2 to 60 characters';
    }
    return null;
  }

  /// Validates a new password for account creation.
  ///
  /// Requires 8 to 128 characters with at least one letter and at least one digit.
  /// Returns an error message if requirements are not met, otherwise null.
  static String? validateNewPassword(String? value) {
    if (value == null || value.isEmpty || value.length < 8) {
      return 'Use at least 8 characters';
    }
    if (value.length > 128) {
      return 'Password cannot exceed 128 characters';
    }
    final hasLetter = RegExp(r'[a-zA-Z]').hasMatch(value);
    final hasDigit = RegExp(r'[0-9]').hasMatch(value);
    if (!hasLetter || !hasDigit) {
      return 'Include a letter and a number';
    }
    return null;
  }

  /// Validates that confirm password matches the new password value.
  static String? validateConfirmPassword(String? value, String password) {
    if (value == null || value.isEmpty || value != password) {
      return 'Passwords do not match';
    }
    return null;
  }
}

/// Validates an email input string.
String? validateEmail(String? value) => AuthValidators.validateEmail(value);

/// Validates a login password input on the login form.
String? validateLoginPassword(String? value) =>
    AuthValidators.validateLoginPassword(value);

/// Validates a user display name input.
String? validateName(String? value) => AuthValidators.validateName(value);

/// Validates a new password for account creation.
String? validateNewPassword(String? value) =>
    AuthValidators.validateNewPassword(value);

/// Validates that confirm password matches the new password value.
String? validateConfirmPassword(String? value, String password) =>
    AuthValidators.validateConfirmPassword(value, password);
