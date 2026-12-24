import '../../../reservations/domain/reservation.dart' show Siege;

/// Issues possibles d'un scan, alignees sur l'enumeration backend `ResultatScan`.
enum ResultatScan {
  valide,
  dejaUtilise,
  invalide,
  annule,
  evenementTermine,
  evenementNonAutorise;

  static ResultatScan depuisServeur(String valeur) => switch (valeur) {
        'VALIDE' => ResultatScan.valide,
        'DEJA_UTILISE' => ResultatScan.dejaUtilise,
        'ANNULE' => ResultatScan.annule,
        'EVENEMENT_TERMINE' => ResultatScan.evenementTermine,
        'EVENEMENT_NON_AUTORISE' => ResultatScan.evenementNonAutorise,
        _ => ResultatScan.invalide,
      };
}

/// Reponse de la mutation `validerBillet`. Ne contient jamais le code QR.
class ResultatValidation {
  const ResultatValidation({
    required this.accepte,
    required this.resultat,
    required this.motif,
    this.participantNom,
    this.siege,
    this.dateValidation,
  });

  final bool accepte;
  final ResultatScan resultat;
  final String motif;
  final String? participantNom;
  final Siege? siege;
  final DateTime? dateValidation;

  factory ResultatValidation.fromJson(Map<String, dynamic> json) {
    final billet = json['billet'] as Map<String, dynamic>?;
    final siege = billet?['siege'] as Map<String, dynamic>?;
    final dateValidation = billet?['dateValidation'] as String?;
    return ResultatValidation(
      accepte: json['accepte'] as bool,
      resultat: ResultatScan.depuisServeur(json['resultat'] as String),
      motif: (json['motif'] as String?) ?? '',
      participantNom: json['participantNom'] as String?,
      siege: siege == null ? null : Siege.fromJson(siege),
      dateValidation: dateValidation == null ? null : DateTime.parse(dateValidation),
    );
  }
}
