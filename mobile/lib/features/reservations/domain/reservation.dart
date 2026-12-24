import '../../events/domain/evenement.dart';

class Siege {
  const Siege({
    required this.id,
    required this.rangee,
    required this.numero,
    required this.occupe,
  });

  final String id;
  final String rangee;
  final int numero;
  final bool occupe;

  String get libelle => '$rangee$numero';

  factory Siege.fromJson(Map<String, dynamic> json) => Siege(
        id: json['id'].toString(),
        rangee: json['rangee'] as String,
        numero: json['numero'] as int,
        occupe: json['occupe'] as bool,
      );
}

class PlanSalle {
  const PlanSalle({
    required this.nbRangees,
    required this.nbColonnes,
    required this.sieges,
  });

  final int nbRangees;
  final int nbColonnes;
  final List<Siege> sieges;

  factory PlanSalle.fromJson(Map<String, dynamic> json) => PlanSalle(
        nbRangees: json['nbRangees'] as int,
        nbColonnes: json['nbColonnes'] as int,
        sieges: (json['sieges'] as List<dynamic>)
            .map((e) => Siege.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class Billet {
  const Billet({
    required this.id,
    required this.codeQR,
    required this.statut,
    required this.dateEmission,
    this.dateValidation,
    this.evenement,
    this.siege,
  });

  final String id;
  final String codeQR;
  final String statut;
  final DateTime dateEmission;
  final DateTime? dateValidation;
  final Evenement? evenement;
  final Siege? siege;

  factory Billet.fromJson(Map<String, dynamic> json) {
    final ev = json['evenement'] as Map<String, dynamic>?;
    final s = json['siege'] as Map<String, dynamic>?;
    final dv = json['dateValidation'] as String?;
    return Billet(
      id: json['id'].toString(),
      codeQR: json['codeQR'] as String,
      statut: json['statut'] as String,
      dateEmission: DateTime.parse(json['dateEmission'] as String),
      dateValidation: dv == null ? null : DateTime.parse(dv),
      evenement: ev == null ? null : Evenement.fromJson(ev),
      siege: s == null ? null : Siege.fromJson(s),
    );
  }
}

class Reservation {
  const Reservation({
    required this.id,
    required this.evenement,
    required this.nombrePlaces,
    required this.statut,
    required this.dateReservation,
    required this.billets,
  });

  final String id;
  final Evenement evenement;
  final int nombrePlaces;
  final String statut;
  final DateTime dateReservation;
  final List<Billet> billets;

  bool get estConfirmee => statut == 'CONFIRMEE';

  bool get estAnnulee => statut == 'ANNULEE';

  bool get aBilletUtilise => billets.any((b) => b.statut == 'UTILISE');

  /// Conforme aux regles backend : CONFIRMEE, avant debut de l'evenement, aucun billet UTILISE.
  bool get peutEtreAnnulee =>
      estConfirmee && DateTime.now().isBefore(evenement.dateDebut) && !aBilletUtilise;

  factory Reservation.fromJson(Map<String, dynamic> json) => Reservation(
        id: json['id'].toString(),
        evenement: Evenement.fromJson(json['evenement'] as Map<String, dynamic>),
        nombrePlaces: json['nombrePlaces'] as int,
        statut: json['statut'] as String,
        dateReservation: DateTime.parse(json['dateReservation'] as String),
        billets: (json['billets'] as List<dynamic>)
            .map((e) => Billet.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
