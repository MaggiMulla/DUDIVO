class CoinService {
  static int _balance = 0;

  static int get balance => _balance;

  static void add(int amount) {
    if (amount <= 0) return;
    _balance += amount;
  }

  static bool spend(int amount) {
    if (amount <= 0 || _balance < amount) {
      return false;
    }

    _balance -= amount;
    return true;
  }

  static void setBalance(int amount) {
    _balance = amount < 0 ? 0 : amount;
  }
}
