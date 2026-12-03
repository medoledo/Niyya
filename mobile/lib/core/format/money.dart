String formatMoney(
  int minorUnits, {
  String currency = 'EGP',
  bool withCurrency = true,
}) {
  final negative = minorUnits < 0;
  final absolute = minorUnits.abs();
  final whole = absolute ~/ 100;
  final fraction = (absolute % 100).toString().padLeft(2, '0');
  final grouped = whole.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final sign = negative ? '-' : '';
  if (!withCurrency) return '$sign$grouped.$fraction';
  return '$sign$currency $grouped.$fraction';
}

String formatCompactMoney(int minorUnits, {String currency = 'EGP'}) {
  final value = minorUnits / 100;
  if (value.abs() >= 1000000) {
    return '$currency ${(value / 1000000).toStringAsFixed(1)}m';
  }
  if (value.abs() >= 10000) {
    return '$currency ${(value / 1000).toStringAsFixed(1)}k';
  }
  return formatMoney(minorUnits, currency: currency);
}
