import 'package:flutter/material.dart';

/// Monday = 1 … Sunday = 7, matching [DateTime.weekday].
const List<String> kBosnianWeekdays = [
  'Ponedjeljak',
  'Utorak',
  'Srijeda',
  'Četvrtak',
  'Petak',
  'Subota',
  'Nedjelja',
];

const List<String> kBosnianMonths = [
  'Januar',
  'Februar',
  'Mart',
  'April',
  'Maj',
  'Juni',
  'Juli',
  'August',
  'Septembar',
  'Oktobar',
  'Novembar',
  'Decembar',
];

String bosnianWeekdayName(DateTime date) => kBosnianWeekdays[date.weekday - 1];

String bosnianMonthName(DateTime date) => kBosnianMonths[date.month - 1];

/// "Srijeda, 30. Septembar" — one phrase, so it stays on one line until the
/// row is too narrow to hold it.
String bosnianLogsDateLabel(DateTime date) =>
    '${bosnianWeekdayName(date)}, ${date.day}. ${bosnianMonthName(date)}';

/// Date group label on the Zapisnici list.
///
/// Stays on one line when it fits. When a large system font makes the phrase
/// wider than the row, the text wraps onto the next line instead of overflowing.
class LogsDateHeader extends StatelessWidget {
  const LogsDateHeader({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final color = Colors.grey[600]?.withValues(alpha: 0.8);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.calendar_today, size: 14, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              bosnianLogsDateLabel(date).toUpperCase(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
