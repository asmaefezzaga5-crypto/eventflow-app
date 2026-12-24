import '../../../core/formats.dart';

class Categorie {
  const Categorie({required this.id, required this.nom});

  final String id;
  final String nom;

  factory Categorie.fromJson(Map<String, dynamic> json) =>
      Categorie(id: json['id'].toString(), nom: json['nom'] as String);
}

class Evenement {
  const Evenement({
    required this.id,
    required this.titre,
    required this.dateDebut,
    required this.dateFin,
    required this.capacite,
    required this.placesDisponibles,
    required this.placesNumerotees,
    required this.statut,
    this.description,
    this.adresse,
    this.ville,
    this.latitude,
    this.longitude,
    this.image,
    this.categorie,
    this.organisateurNom,
  });

  final String id;
  final String titre;
  final String? description;
  final DateTime dateDebut;
  final DateTime dateFin;
  final String? adresse;
  final String? ville;
  final double? latitude;
  final double? longitude;
  final int capacite;
  final int placesDisponibles;
  final String? image;
  final bool placesNumerotees;
  final String statut;
  final Categorie? categorie;
  final String? organisateurNom;

  bool get estComplet => placesDisponibles <= 0;

  factory Evenement.fromJson(Map<String, dynamic> json) {
    final categorie = json['categorie'] as Map<String, dynamic>?;
    final organisateur = json['organisateur'] as Map<String, dynamic>?;
    return Evenement(
      id: json['id'].toString(),
      titre: json['titre'] as String,
      description: json['description'] as String?,
      dateDebut: DateTime.parse(json['dateDebut'] as String),
      dateFin: DateTime.parse(json['dateFin'] as String),
      adresse: json['adresse'] as String?,
      ville: json['ville'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      capacite: json['capacite'] as int,
      placesDisponibles: json['placesDisponibles'] as int,
      image: json['image'] as String?,
      placesNumerotees: json['placesNumerotees'] as bool,
      statut: json['statut'] as String,
      categorie: categorie == null ? null : Categorie.fromJson(categorie),
      organisateurNom: organisateur?['nom'] as String?,
    );
  }
}

class PageEvenements {
  const PageEvenements({
    required this.contenu,
    required this.page,
    required this.totalPages,
    required this.totalElements,
    this.depuisCache = false,
  });

  final List<Evenement> contenu;
  final int page;
  final int totalPages;
  final int totalElements;

  /// Vrai si la page vient du cache local (hors connexion).
  final bool depuisCache;

  factory PageEvenements.fromJson(Map<String, dynamic> json, {bool depuisCache = false}) =>
      PageEvenements(
        contenu: (json['contenu'] as List<dynamic>)
            .map((e) => Evenement.fromJson(e as Map<String, dynamic>))
            .toList(),
        page: json['page'] as int,
        totalPages: json['totalPages'] as int,
        totalElements: json['totalElements'] as int,
        depuisCache: depuisCache,
      );
}

class FiltreEvenements {
  const FiltreEvenements({this.motCle, this.categorieId, this.ville});

  final String? motCle;
  final String? categorieId;
  final String? ville;

  FiltreEvenements avecMotCle(String? valeur) =>
      FiltreEvenements(motCle: valeur, categorieId: categorieId, ville: ville);

  FiltreEvenements avecCategorie(String? valeur) =>
      FiltreEvenements(motCle: motCle, categorieId: valeur, ville: ville);

  FiltreEvenements avecVille(String? valeur) =>
      FiltreEvenements(motCle: motCle, categorieId: categorieId, ville: valeur);

  bool get estVide => motCle == null && categorieId == null && ville == null;

  /// Variables GraphQL : seuls les criteres renseignes sont envoyes.
  Map<String, dynamic> versVariables() => {
        if (motCle != null) 'motCle': motCle,
        if (categorieId != null) 'categorieId': categorieId,
        if (ville != null) 'ville': ville,
      };

  /// Cle de cache de ce filtre.
  String get cle => '${motCle ?? ''}|${categorieId ?? ''}|${ville ?? ''}';
}

/// Donnees d'entree pour la mutation GraphQL `creerEvenement`.
class CreationEvenementInput {
  const CreationEvenementInput({
    required this.titre,
    required this.categorieId,
    required this.dateDebut,
    required this.dateFin,
    required this.capacite,
    this.description,
    this.adresse,
    this.ville,
    this.latitude,
    this.longitude,
    this.placesNumerotees = false,
    this.nbRangees,
    this.nbColonnes,
  });

  final String titre;
  final String? description;
  final String categorieId;
  final DateTime dateDebut;
  final DateTime dateFin;
  final String? adresse;
  final String? ville;
  final double? latitude;
  final double? longitude;
  final int capacite;
  final bool placesNumerotees;
  final int? nbRangees;
  final int? nbColonnes;

  int get capaciteEffective =>
      placesNumerotees && nbRangees != null && nbColonnes != null ? nbRangees! * nbColonnes! : capacite;

  Map<String, dynamic> versVariables() {
    final desc = description?.trim();
    final adr = adresse?.trim();
    final vil = ville?.trim();
    return {
      'titre': titre.trim(),
      if (desc != null && desc.isNotEmpty) 'description': desc,
      'categorieId': categorieId,
      'dateDebut': formatIso8601Local(dateDebut),
      'dateFin': formatIso8601Local(dateFin),
      if (adr != null && adr.isNotEmpty) 'adresse': adr,
      if (vil != null && vil.isNotEmpty) 'ville': vil,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      'capacite': capaciteEffective,
      'placesNumerotees': placesNumerotees,
      if (placesNumerotees && nbRangees != null) 'nbRangees': nbRangees,
      if (placesNumerotees && nbColonnes != null) 'nbColonnes': nbColonnes,
    };
  }
}
