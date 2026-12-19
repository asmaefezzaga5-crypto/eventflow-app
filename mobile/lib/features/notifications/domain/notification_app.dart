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
        return Icons.check_circle_outline;
      case 'RAPPEL':
        return Icons.alarm;
      case 'PLACE_LIBEREE':
        return Icons.event_seat;
      case 'NOUVEAU_MESSAGE':
        return Icons.chat_bubble_outline;
      case 'ALERTE_METEO':
        return Icons.thunderstorm;
      case 'EVENEMENT_ANNULE':
        return Icons.event_busy;
      default:
        return Icons.notifications_none;
    }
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
