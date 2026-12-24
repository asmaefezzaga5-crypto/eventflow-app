class Avis {
  const Avis({
    required this.id,
    required this.note,
    required this.dateCreation,
    required this.auteurNom,
    this.commentaire,
  });

  final String id;
  final int note;
  final String? commentaire;
  final DateTime dateCreation;
  final String auteurNom;

  factory Avis.fromJson(Map<String, dynamic> j) => Avis(
        id: j['id'].toString(),
        note: (j['note'] as num).toInt(),
        commentaire: j['commentaire'] as String?,
        dateCreation: DateTime.parse(j['dateCreation'] as String),
        auteurNom: j['auteurNom'] as String,
      );
}

/// Note moyenne et liste des avis d'un événement.
class ResumeAvis {
  const ResumeAvis({
    required this.noteMoyenne,
    required this.nbAvis,
    required this.avis,
  });

  /// Null s'il n'y a encore aucun avis.
  final double? noteMoyenne;
  final int nbAvis;
  final List<Avis> avis;
}
