/// RegEx phone number validation tailored for India (+91) and international codes.
abstract final class PhoneValidator {
  /// Valid 10-digit Indian mobile numbers start with 6, 7, 8, or 9.
  static final RegExp indiaMobileRegex = RegExp(r'^[6-9]\d{9}$');

  /// Standard E.164 subscriber length (7–15 digits) for other country codes.
  static final RegExp generalMobileRegex = RegExp(r'^\d{7,15}$');

  static int maxLengthForCode(String dialCode) => dialCode == '+91' ? 10 : 15;

  static bool isValid(String dialCode, String rawNumber) {
    final digits = rawNumber.replaceAll(RegExp(r'\D'), '');
    if (dialCode == '+91') {
      return indiaMobileRegex.hasMatch(digits);
    }
    return generalMobileRegex.hasMatch(digits);
  }

  static String? errorMessage(String dialCode, String rawNumber) {
    final digits = rawNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number';
    }
    if (dialCode == '+91') {
      if (digits.length != 10) {
        return 'Enter a 10-digit Indian mobile number';
      }
      if (!indiaMobileRegex.hasMatch(digits)) {
        return 'Indian mobile number must start with 6, 7, 8, or 9';
      }
      return null;
    }
    if (!generalMobileRegex.hasMatch(digits)) {
      return 'Enter a valid phone number (7–15 digits)';
    }
    return null;
  }
}
