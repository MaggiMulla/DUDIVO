class ProfileCustomizationService {
  static String? _backgroundImage;
  static String _avatarShape = 'circle';

  static String? get backgroundImage => _backgroundImage;

  static String get avatarShape => _avatarShape;

  static void setBackground(String? value) {
    _backgroundImage = value;
  }

  static void setAvatarShape(String value) {
    const allowed = {
      'circle',
      'rounded',
      'square',
    };

    if (allowed.contains(value)) {
      _avatarShape = value;
    }
  }
}
