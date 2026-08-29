class PremiumStatus {
  final bool active;
  final DateTime? expiresAt;

  const PremiumStatus({
    required this.active,
    this.expiresAt,
  });

  bool get isActive {
    if (!active) return false;
    if (expiresAt == null) return true;
    return expiresAt!.isAfter(DateTime.now());
  }
}
