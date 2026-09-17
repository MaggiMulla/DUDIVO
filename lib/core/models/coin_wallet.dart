class CoinWallet {
  final int balance;

  const CoinWallet({
    required this.balance,
  });

  CoinWallet copyWith({
    int? balance,
  }) {
    return CoinWallet(
      balance: balance ?? this.balance,
    );
  }
}
