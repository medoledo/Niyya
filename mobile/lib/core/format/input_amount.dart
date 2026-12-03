int? parseAmountToMinor(String raw) {
  final normalized = raw.trim().replaceAll(',', '');
  if (normalized.isEmpty) return null;
  final value = double.tryParse(normalized);
  if (value == null || value <= 0) return null;
  final minor = (value * 100).round();
  return minor > 0 ? minor : null;
}
