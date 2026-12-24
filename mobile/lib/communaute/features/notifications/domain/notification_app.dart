import 'package:flutter/material.dart';

class NotificationApp {
  const NotificationApp({
    required this.id,
    required this.type,
    required this.titre,
    required this.contenu,
    required this.dateEnvoi,
    required this.lue,
  });

  final String id;
  final String type;
  final String titre;
  final String contenu;
  final DateTime? dateEnvoi;
  final bool lue;

  IconData get icone {
    switch (type) {
      case 'CONFIRMATION':
        return Icons.confirmation_number_rounded;
      case 'RAPPEL':
        return Icons.alarm_rounded;
      case 'PLACE_LIBEREE':
        return Icons.event_seat_rounded;
      case 'NOUVEAU_MESSAGE':
        return Icons.chat_bubble_rounded;
      case 'ALERTE_METEO':
        return Icons.thunderstorm_rounded;
      case 'EVENEMENT_ANNULE':
        return Icons.event_busy_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color get couleur {
    switch (type) {
      case 'CONFIRMATION':
        return const Color(0xFF16A34A);
      case 'RAPPEL':
        return const Color(0xFF6D28D9);
      case 'PLACE_LIBEREE':
        return const Color(0xFF0EA5E9);
      case 'NOUVEAU_MESSAGE':
        return const Color(0xFF8B5CF6);
      case 'ALERTE_METEO':
        return const Color(0xFFF59E0B);
      case 'EVENEMENT_ANNULE':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFF6D28D9);
    }
  }

  String get categorie {
    switch (type) {
      case 'CONFIRMATION':
        return 'Réservation';
      case 'RAPPEL':
        return 'Rappel';
      case 'PLACE_LIBEREE':
        return 'Place libérée';
      case 'NOUVEAU_MESSAGE':
        return 'Message';
      case 'ALERTE_METEO':
        return 'Météo';
      case 'EVENEMENT_ANNULE':
        return 'Annulation';
      default:
        return 'Info';
    }
  }

  /// « À l'instant », « il y a 5 min », « il y a 3 h », « Hier 14:30 », « 12/12 09:00 ».
  String quand([DateTime? maintenant]) {
    final d = dateEnvoi;
    if (d == null) return '';
    final now = maintenant ?? DateTime.now();
    final hhmm =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final jour = DateTime(d.year, d.month, d.day);
    final aujourdhui = DateTime(now.year, now.month, now.day);
    final ecartJours = aujourdhui.difference(jour).inDays;
    final minutes = now.difference(d).inMinutes;
    if (ecartJours == 0) {
      if (minutes < 1) return "À l'instant";
      if (minutes < 60) return 'il y a $minutes min';
      if (minutes < 360) return 'il y a ${minutes ~/ 60} h';
      return "Aujourd'hui $hhmm";
    }
    if (ecartJours == 1) return 'Hier $hhmm';
    final jj = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$jj/$mm $hhmm';
  }

  /// Titre de la section : « Aujourd'hui », « Hier » ou « Plus tôt ».
  String get groupe {
    final d = dateEnvoi;
    if (d == null) return 'Plus tôt';
    final now = DateTime.now();
    final ecart = DateTime(now.year, now.month, now.day)
        .difference(DateTime(d.year, d.month, d.day))
        .inDays;
    if (ecart <= 0) return "Aujourd'hui";
    if (ecart == 1) return 'Hier';
    return 'Plus tôt';
  }

  factory NotificationApp.fromJson(Map<String, dynamic> j) => NotificationApp(
        id: j['id'].toString(),
        type: j['type'] as String,
        titre: j['titre'] as String,
        contenu: j['contenu'] as String,
        dateEnvoi: DateTime.tryParse(j['dateEnvoi'] as String? ?? ''),
        lue: j['lue'] as bool,
      );
}
