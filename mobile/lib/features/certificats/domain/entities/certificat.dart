class Certificat {
  const Certificat({
    required this.numero,
    required this.dateGeneration,
    required this.participantNom,
    required this.evenementTitre,
    required this.evenementDate,
    this.adresse,
    this.ville,
  });

  final String numero;
  final DateTime? dateGeneration;
  final String participantNom;
  final String evenementTitre;
  final DateTime evenementDate;
  final String? adresse;
  final String? ville;

  String get lieu {
    final parties = [adresse, ville].whereType<String>().where((p) => p.trim().isNotEmpty);
    return parties.isEmpty ? 'Lieu non précisé' : parties.join(', ');
  }

  factory Certificat.fromJson(Map<String, dynamic> json) {
    final evenement = json['evenement'] as Map<String, dynamic>;
    final participant = json['participant'] as Map<String, dynamic>;
    return Certificat(
      numero: json['numero'] as String,
      dateGeneration: DateTime.tryParse(json['dateGeneration'] as String),
      participantNom: participant['nom'] as String,
      evenementTitre: evenement['titre'] as String,
      evenementDate: DateTime.parse(evenement['dateDebut'] as String),
      adresse: evenement['adresse'] as String?,
      ville: evenement['ville'] as String?,
    );
  }
}

class VerificationCertificat {
  const VerificationCertificat({
    required this.valide,
    required this.numero,
    this.participantNom,
    this.evenementTitre,
    this.dateGeneration,
  });

  final bool valide;
  final String numero;
  final String? participantNom;
  final String? evenementTitre;
  final DateTime? dateGeneration;

  factory VerificationCertificat.fromJson(Map<String, dynamic> json) => VerificationCertificat(
        valide: json['valide'] as bool,
        numero: json['numero'] as String,
        participantNom: json['participantNom'] as String?,
        evenementTitre: json['evenementTitre'] as String?,
        dateGeneration: DateTime.tryParse(json['dateGeneration'] as String? ?? ''),
      );
}
