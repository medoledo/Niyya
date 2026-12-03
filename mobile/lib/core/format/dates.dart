import 'package:intl/intl.dart';

String greetingFor(DateTime value) {
  final hour = value.hour;
  if (hour < 12) return 'Good morning';
  if (hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String relativeDay(DateTime value) {
  final local = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  return DateFormat('d MMM').format(local);
}

String monthDay(DateTime value) => DateFormat('d MMM').format(value.toLocal());

String shortDate(DateTime? value) {
  if (value == null) return 'No deadline';
  return DateFormat('d MMM yyyy').format(value.toLocal());
}

String monthKey(DateTime value) => DateFormat('yyyy-MM').format(value.toLocal());
