/// Point d'une courbe : debut du jour ou de l'heure et valeur reelle (fournie par le backend).
class PointSerie {
  const PointSerie({required this.instant, required this.valeur});

  final DateTime instant;
  final int valeur;

  factory PointSerie.fromJson(Map<String, dynamic> json) => PointSerie(
        instant: DateTime.parse(json['instant'] as String),
        valeur: json['valeur'] as int,
      );
}

/// Statistiques d'un evenement, calculees par le serveur. Aucune valeur n'est calculee ni inventee ici.
class StatistiquesDetaillees {
  const StatistiquesDetaillees({
    required this.capacite,
    required this.placesReservees,
    required this.placesDisponibles,
    required this.tauxRemplissage,
    required this.reservationsConfirmees,
    required this.reservationsAnnulees,
    required this.billetsValides,
    required this.billetsUtilises,
    required this.billetsAnnules,
    required this.billetsExpires,
    required this.evenementTermine,
    required this.participantsAbsents,
    required this.tauxPresence,
    required this.reservationsParJour,
    required this.entreesParHeure,
  });

  final int capacite;
  final int placesReservees;
  final int placesDisponibles;
  final double tauxRemplissage;
  final int reservationsConfirmees;
  final int reservationsAnnulees;
  final int billetsValides;
  final int billetsUtilises;
  final int billetsAnnules;
  final int billetsExpires;
  final bool evenementTermine;
  final int participantsAbsents;
  final double tauxPresence;
  final List<PointSerie> reservationsParJour;
  final List<PointSerie> entreesParHeure;

  factory StatistiquesDetaillees.fromJson(Map<String, dynamic> json) {
    List<PointSerie> points(String cle) => (json[cle] as List<dynamic>)
        .map((e) => PointSerie.fromJson(e as Map<String, dynamic>))
        .toList();
    return StatistiquesDetaillees(
      capacite: json['capacite'] as int,
      placesReservees: json['placesReservees'] as int,
      placesDisponibles: json['placesDisponibles'] as int,
      tauxRemplissage: (json['tauxRemplissage'] as num).toDouble(),
      reservationsConfirmees: json['reservationsConfirmees'] as int,
      reservationsAnnulees: json['reservationsAnnulees'] as int,
      billetsValides: json['billetsValides'] as int,
      billetsUtilises: json['billetsUtilises'] as int,
      billetsAnnules: json['billetsAnnules'] as int,
      billetsExpires: json['billetsExpires'] as int,
      evenementTermine: json['evenementTermine'] as bool,
      participantsAbsents: json['participantsAbsents'] as int,
      tauxPresence: (json['tauxPresence'] as num).toDouble(),
      reservationsParJour: points('reservationsParJour'),
      entreesParHeure: points('entreesParHeure'),
    );
  }
}

/// Billet vu par l'organisateur : ni code QR ni signature.
class BilletResume {
  const BilletResume({required this.id, required this.statut, this.dateValidation, this.siege});

  final String id;
  final String statut;
  final DateTime? dateValidation;
  final String? siege;

  factory BilletResume.fromJson(Map<String, dynamic> json) {
    final dv = json['dateValidation'] as String?;
    return BilletResume(
      id: json['id'].toString(),
      statut: json['statut'] as String,
      dateValidation: dv == null ? null : DateTime.parse(dv),
      siege: json['siege'] as String?,
    );
  }
}

/// Reservation d'un participant : le nom seulement (le serveur n'expose pas l'e-mail).
class ReservationParticipant {
  const ReservationParticipant({
    required this.reservationId,
    required this.participantNom,
    required this.nombrePlaces,
    required this.statut,
    required this.dateReservation,
    required this.billets,
  });

  final String reservationId;
  final String participantNom;
  final int nombrePlaces;
  final String statut;
  final DateTime dateReservation;
  final List<BilletResume> billets;

  bool get estConfirmee => statut == 'CONFIRMEE';

  factory ReservationParticipant.fromJson(Map<String, dynamic> json) => ReservationParticipant(
        reservationId: json['reservationId'].toString(),
        participantNom: json['participantNom'] as String,
        nombrePlaces: json['nombrePlaces'] as int,
        statut: json['statut'] as String,
        dateReservation: DateTime.parse(json['dateReservation'] as String),
        billets: (json['billets'] as List<dynamic>)
            .map((e) => BilletResume.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PageReservationsEvenement {
  const PageReservationsEvenement({
    required this.contenu,
    required this.page,
    required this.totalElements,
    required this.totalPages,
  });

  final List<ReservationParticipant> contenu;
  final int page;
  final int totalElements;
  final int totalPages;

  factory PageReservationsEvenement.fromJson(Map<String, dynamic> json) => PageReservationsEvenement(
        contenu: (json['contenu'] as List<dynamic>)
            .map((e) => ReservationParticipant.fromJson(e as Map<String, dynamic>))
            .toList(),
        page: json['page'] as int,
        totalElements: json['totalElements'] as int,
        totalPages: json['totalPages'] as int,
      );
}

/// Une entree validee a l'evenement.
class HistoriqueValidation {
  const HistoriqueValidation({
    required this.billetId,
    required this.participantNom,
    required this.dateValidation,
    this.siege,
  });

  final String billetId;
  final String participantNom;
  final DateTime dateValidation;
  final String? siege;

  factory HistoriqueValidation.fromJson(Map<String, dynamic> json) => HistoriqueValidation(
        billetId: json['billetId'].toString(),
        participantNom: json['participantNom'] as String,
        dateValidation: DateTime.parse(json['dateValidation'] as String),
        siege: json['siege'] as String?,
      );
}
