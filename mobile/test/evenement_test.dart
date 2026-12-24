import 'package:eventflow_mobile/core/formats.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final json = <String, dynamic>{
    'id': '7',
    'titre': 'Conférence IA',
    'description': 'Introduction à l\'IA',
    'dateDebut': '2027-01-20T18:30',
    'dateFin': '2027-01-20T21:00',
    'adresse': 'FST',
    'ville': 'Tétouan',
    'latitude': 35.57,
    'longitude': -5.37,
    'capacite': 100,
    'placesDisponibles': 0,
    'image': null,
    'placesNumerotees': false,
    'statut': 'APPROUVE',
    'categorie': {'id': '1', 'nom': 'Universitaire'},
    'organisateur': {'id': '2', 'nom': 'Ilham'},
  };

  test('un evenement est lu depuis le JSON du serveur', () {
    final e = Evenement.fromJson(json);
    expect(e.id, '7');
    expect(e.dateDebut, DateTime(2027, 1, 20, 18, 30));
    expect(e.categorie?.nom, 'Universitaire');
    expect(e.organisateurNom, 'Ilham');
    expect(e.latitude, 35.57);
  });

  test('un evenement sans place disponible est complet', () {
    expect(Evenement.fromJson(json).estComplet, isTrue);
    expect(Evenement.fromJson({...json, 'placesDisponibles': 3}).estComplet, isFalse);
  });

  test('une page d\'evenements garde l\'origine cache', () {
    final page = PageEvenements.fromJson(
      {'contenu': [json], 'page': 0, 'totalPages': 3, 'totalElements': 25},
      depuisCache: true,
    );
    expect(page.contenu, hasLength(1));
    expect(page.totalPages, 3);
    expect(page.depuisCache, isTrue);
  });

  test('le filtre n\'envoie que les criteres renseignes', () {
    expect(const FiltreEvenements().versVariables(), isEmpty);
    final filtre = const FiltreEvenements().avecMotCle('ia').avecVille('Tétouan');
    expect(filtre.versVariables(), {'motCle': 'ia', 'ville': 'Tétouan'});
    expect(filtre.avecCategorie('2').versVariables().containsKey('categorieId'), isTrue);
    expect(filtre.estVide, isFalse);
  });

  test('formatIso8601Local produit le format attendu par Spring LocalDateTime', () {
    expect(formatIso8601Local(DateTime(2027, 1, 20, 18, 30, 5)), '2027-01-20T18:30:05');
  });

  test('CreationEvenementInput produit les variables GraphQL sans places numerotees', () {
    final input = CreationEvenementInput(
      titre: '  Conférence IA  ',
      description: '  Introduction  ',
      categorieId: '1',
      dateDebut: DateTime(2027, 1, 20, 18, 30),
      dateFin: DateTime(2027, 1, 20, 21, 0),
      ville: 'Tétouan',
      adresse: '',
      latitude: 35.57,
      longitude: -5.37,
      capacite: 100,
    );

    final vars = input.versVariables();
    expect(vars['titre'], 'Conférence IA');
    expect(vars['description'], 'Introduction');
    expect(vars['categorieId'], '1');
    expect(vars['dateDebut'], '2027-01-20T18:30:00');
    expect(vars['dateFin'], '2027-01-20T21:00:00');
    expect(vars['ville'], 'Tétouan');
    expect(vars.containsKey('adresse'), isFalse);
    expect(vars['latitude'], 35.57);
    expect(vars['longitude'], -5.37);
    expect(vars['capacite'], 100);
    expect(vars['placesNumerotees'], isFalse);
    expect(vars.containsKey('nbRangees'), isFalse);
    expect(vars.containsKey('nbColonnes'), isFalse);
  });

  test('CreationEvenementInput calcule capacite = nbRangees x nbColonnes si numerote', () {
    final input = CreationEvenementInput(
      titre: 'Concert',
      categorieId: '2',
      dateDebut: DateTime(2027, 3, 5, 20, 0),
      dateFin: DateTime(2027, 3, 5, 23, 0),
      capacite: 1,
      placesNumerotees: true,
      nbRangees: 3,
      nbColonnes: 4,
    );

    final vars = input.versVariables();
    expect(vars['placesNumerotees'], isTrue);
    expect(vars['nbRangees'], 3);
    expect(vars['nbColonnes'], 4);
    expect(vars['capacite'], 12);
  });
}
