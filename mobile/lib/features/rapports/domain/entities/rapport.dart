enum TypeRapport {
  general('GENERAL', 'Rapport général'),
  participants('PARTICIPANTS', 'Rapport des participants'),
  frequentation('FREQUENTATION', 'Rapport de fréquentation'),
  listeAttente('LISTE_ATTENTE', 'Rapport de liste d\'attente'),
  global('GLOBAL', 'Rapport global');

  const TypeRapport(this.code, this.libelle);

  final String code;
  final String libelle;

  static TypeRapport depuis(String code) => values.firstWhere((t) => t.code == code);
}

class Rapport {
  const Rapport({
    required this.id,
    required this.type,
    required this.nomFichier,
    required this.auteurNom,
    required this.dateGeneration,
    required this.urlPdf,
    this.evenementTitre,
    this.periodeDebut,
    this.periodeFin,
  });

  final String id;
  final TypeRapport type;
  final String nomFichier;
  final String auteurNom;
  final DateTime dateGeneration;
  final String urlPdf;
  final String? evenementTitre;
  final String? periodeDebut;
  final String? periodeFin;

  String get sujet => evenementTitre ?? 'Période du ${periodeDebut ?? '?'} au ${periodeFin ?? '?'}';

  factory Rapport.fromJson(Map<String, dynamic> json) => Rapport(
        id: json['id'].toString(),
        type: TypeRapport.depuis(json['type'] as String),
        nomFichier: json['nomFichier'] as String,
        auteurNom: json['auteurNom'] as String,
        dateGeneration: DateTime.parse(json['dateGeneration'] as String),
        urlPdf: json['urlPdf'] as String,
        evenementTitre: json['evenementTitre'] as String?,
        periodeDebut: json['periodeDebut'] as String?,
        periodeFin: json['periodeFin'] as String?,
      );
}
