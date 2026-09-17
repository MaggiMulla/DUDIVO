class DudivoIdentity {
  DudivoIdentity._();

  static String codeFromUserId(String userId) {
    final clean = userId
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();

    if (clean.isEmpty) {
      return 'DV-0000-0000';
    }

    final normalized = clean.padRight(
      8,
      '0',
    );

    return 'DV-${normalized.substring(0, 4)}-${normalized.substring(4, 8)}';
  }

  static String shortCode(String userId) {
    final code = codeFromUserId(userId);

    return code.replaceFirst('DV-', '');
  }
}
