import 'package:intl/intl.dart';

String formatDateHeure(DateTime date) =>
    DateFormat("EEE d MMM yyyy '·' HH:mm", 'fr').format(date);

String formatDateCourte(DateTime date) => DateFormat('d MMM', 'fr').format(date);

/// Exemple : "mer. 20 janv. 2027 · 18:30 - 21:00" (ou deux dates si l'evenement dure plusieurs jours).
String formatPlage(DateTime debut, DateTime fin) {
  final memeJour = debut.year == fin.year && debut.month == fin.month && debut.day == fin.day;
  if (memeJour) {
    return '${formatDateHeure(debut)} - ${DateFormat('HH:mm', 'fr').format(fin)}';
  }
  return '${formatDateHeure(debut)} → ${formatDateHeure(fin)}';
}

/// Format ISO-8601 local attendu par le backend (ex. 2026-12-20T18:30:00).
String formatIso8601Local(DateTime date) =>
    DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(date.isUtc ? date.toLocal() : date);
