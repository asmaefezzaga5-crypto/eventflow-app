import 'dart:math' as math;

import 'meteo.dart';

class Categorie {
  const Categorie({required this.id, required this.nom});

  final String id;
  final String nom;

  factory Categorie.fromJson(Map<String, dynamic> j) =>
      Categorie(id: j['id'].toString(), nom: j['nom'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'nom': nom};
}

class Evenement {
  const Evenement({
    required this.id,
    required this.titre,
    required this.dateDebut,
    required this.dateFin,
    required this.capacite,
    required this.placesDisponibles,
    required this.statut,
    this.description,
    this.adresse,
    this.ville,
    this.latitude,
    this.longitude,
    this.image,
    this.categorie,
    this.organisateurNom,
    this.meteo,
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
  final String statut;
  final Categorie? categorie;
  final String? organisateurNom;

  /// Renseignée seulement par la requête de détail (null au-delà de 15 jours).
  final Meteo? meteo;

  bool get complet => placesDisponibles <= 0;

  bool get aUnePosition => latitude != null && longitude != null;

  /// "Adresse, Ville" (ce qui existe).
  String get lieu => [adresse, ville]
      .where((e) => e != null && e.trim().isNotEmpty)
      .join(', ');

  /// Distance en km depuis un point (null si l'événement n'a pas de GPS).
  double? distanceDepuis(double lat, double lon) => aUnePosition
      ? distanceKm(lat, lon, latitude!, longitude!)
      : null;

  factory Evenement.fromJson(Map<String, dynamic> j) => Evenement(
        id: j['id'].toString(),
        titre: j['titre'] as String,
        description: j['description'] as String?,
        dateDebut: DateTime.parse(j['dateDebut'] as String),
        dateFin: DateTime.parse(j['dateFin'] as String),
        adresse: j['adresse'] as String?,
        ville: j['ville'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
        capacite: (j['capacite'] as num).toInt(),
        placesDisponibles: (j['placesDisponibles'] as num).toInt(),
        image: j['image'] as String?,
        statut: j['statut'] as String,
        categorie: j['categorie'] == null
            ? null
            : Categorie.fromJson(j['categorie'] as Map<String, dynamic>),
        organisateurNom:
            (j['organisateur'] as Map<String, dynamic>?)?['nom'] as String?,
        meteo: j['meteo'] == null
            ? null
            : Meteo.fromJson(j['meteo'] as Map<String, dynamic>),
      );

  /// Même forme que la réponse GraphQL : sert au cache hors ligne et aux favoris.
  Map<String, dynamic> toJson() => {
        'id': id,
        'titre': titre,
        'description': description,
        'dateDebut': dateDebut.toIso8601String(),
        'dateFin': dateFin.toIso8601String(),
        'adresse': adresse,
        'ville': ville,
        'latitude': latitude,
        'longitude': longitude,
        'capacite': capacite,
        'placesDisponibles': placesDisponibles,
        'image': image,
        'statut': statut,
        'categorie': categorie?.toJson(),
        'organisateur': {'nom': organisateurNom},
      };
}

class PageEvenements {
  const PageEvenements({
    required this.contenu,
    required this.page,
    required this.totalElements,
    required this.totalPages,
    this.horsLigne = false,
  });

  final List<Evenement> contenu;
  final int page;
  final int totalElements;
  final int totalPages;

  /// Vrai quand la liste vient du cache local (serveur injoignable).
  final bool horsLigne;
}

class FiltreEvenements {
  const FiltreEvenements({
    this.motCle = '',
    this.categorieId,
    this.ville = '',
    this.aPartirDe,
    this.rayonKm,
  });

  final String motCle;
  final String? categorieId;
  final String ville;
  final DateTime? aPartirDe;

  /// Distance max autour de l'utilisateur (filtrée côté application).
  final double? rayonKm;

  FiltreEvenements avecMotCle(String v) => FiltreEvenements(
      motCle: v,
      categorieId: categorieId,
      ville: ville,
      aPartirDe: aPartirDe,
      rayonKm: rayonKm);

  FiltreEvenements avecCategorie(String? id) => FiltreEvenements(
      motCle: motCle,
      categorieId: id,
      ville: ville,
      aPartirDe: aPartirDe,
      rayonKm: rayonKm);

  FiltreEvenements avecAvances(
          {required String ville, DateTime? aPartirDe, double? rayonKm}) =>
      FiltreEvenements(
          motCle: motCle,
          categorieId: categorieId,
          ville: ville,
          aPartirDe: aPartirDe,
          rayonKm: rayonKm);

  bool get avancesActifs =>
      ville.trim().isNotEmpty || aPartirDe != null || rayonKm != null;

  bool get actif =>
      motCle.trim().isNotEmpty || categorieId != null || avancesActifs;

  /// Variables GraphQL : on n'envoie que les critères renseignés.
  Map<String, dynamic> toJson() => {
        if (motCle.trim().isNotEmpty) 'motCle': motCle.trim(),
        if (categorieId != null) 'categorieId': categorieId,
        if (ville.trim().isNotEmpty) 'ville': ville.trim(),
        if (aPartirDe != null) 'aPartirDe': _debutDeJour(aPartirDe!),
      };
}

String _deuxChiffres(int n) => n.toString().padLeft(2, '0');

String _debutDeJour(DateTime d) =>
    '${d.year}-${_deuxChiffres(d.month)}-${_deuxChiffres(d.day)}T00:00:00';

/// Distance à vol d'oiseau (formule de haversine), en km.
double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const rayonTerre = 6371.0;
  double rad(double deg) => deg * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLon = rad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return 2 * rayonTerre * math.asin(math.sqrt(a));
}

const _mois = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'
];

/// Ex. : "20 déc. 2026".
String formaterDate(DateTime d) => '${d.day} ${_mois[d.month - 1]} ${d.year}';

/// Ex. : "20 déc. 2026 à 18:30".
String formaterDateHeure(DateTime d) =>
    '${formaterDate(d)} à ${_deuxChiffres(d.hour)}:${_deuxChiffres(d.minute)}';
