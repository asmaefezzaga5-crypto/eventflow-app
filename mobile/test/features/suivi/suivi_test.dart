import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/suivi/domain/entities/suivi.dart';
import 'package:eventflow_mobile/features/suivi/domain/repositories/suivi_repository.dart';
import 'package:eventflow_mobile/features/suivi/presentation/controllers/participants_controller.dart';
import 'package:eventflow_mobile/features/suivi/presentation/providers/suivi_providers.dart';
import 'package:eventflow_mobile/features/suivi/presentation/screens/participants_screen.dart';
import 'package:eventflow_mobile/features/suivi/presentation/screens/tableau_de_bord_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

StatistiquesDetaillees stats({
  bool termine = false,
  List<PointSerie> reservationsParJour = const [],
  List<PointSerie> entrees = const [],
}) =>
    StatistiquesDetaillees(
      capacite: 50,
      placesReservees: 12,
      placesDisponibles: 38,
      tauxRemplissage: 24,
      reservationsConfirmees: 5,
      reservationsAnnulees: 2,
      billetsValides: 7,
      billetsUtilises: 4,
      billetsAnnules: 1,
      billetsExpires: 0,
      evenementTermine: termine,
      participantsAbsents: 9,
      tauxPresence: 33.3,
      reservationsParJour: reservationsParJour,
      entreesParHeure: entrees,
    );

ReservationParticipant reservation(String id, String nom, {String statut = 'CONFIRMEE', int places = 2}) =>
    ReservationParticipant(
      reservationId: id,
      participantNom: nom,
      nombrePlaces: places,
      statut: statut,
      dateReservation: DateTime(2026, 12, 1, 9),
      billets: [
        BilletResume(id: '${id}1', statut: 'UTILISE', dateValidation: DateTime(2030, 1, 10, 18, 5)),
        BilletResume(id: '${id}2', statut: statut == 'ANNULEE' ? 'ANNULE' : 'VALIDE'),
      ],
    );

class FauxSuivi implements SuiviRepository {
  FauxSuivi({this.statistiquesFn, this.pages});

  Future<StatistiquesDetaillees> Function(int appel)? statistiquesFn;
  List<PageReservationsEvenement>? pages;
  int appelsStats = 0;
  int appelsHistorique = 0;
  final List<({String? recherche, String? statut, int page})> appelsReservations = [];
  List<HistoriqueValidation> entrees = const [];

  @override
  Future<StatistiquesDetaillees> statistiques(String evenementId) {
    appelsStats++;
    return statistiquesFn != null ? statistiquesFn!(appelsStats) : Future.value(stats());
  }

  @override
  Future<PageReservationsEvenement> reservations(String evenementId,
      {String? recherche, String? statut, int page = 0, int taille = 20}) async {
    appelsReservations.add((recherche: recherche, statut: statut, page: page));
    final liste = pages ?? [PageReservationsEvenement(contenu: const [], page: 0, totalElements: 0, totalPages: 1)];
    return liste[page.clamp(0, liste.length - 1)];
  }

  @override
  Future<List<HistoriqueValidation>> historique(String evenementId, {int limite = 50}) async {
    appelsHistorique++;
    return entrees;
  }
}

Evenement evenement() => Evenement(
      id: '10',
      titre: 'Conférence Flutter',
      dateDebut: DateTime(2030, 1, 10, 18),
      dateFin: DateTime(2030, 1, 10, 21),
      capacite: 50,
      placesDisponibles: 38,
      placesNumerotees: false,
      statut: 'APPROUVE',
      ville: 'Tanger',
    );

Widget appli(FauxSuivi repo, Widget home) => ProviderScope(
      overrides: [
        suiviRepositoryProvider.overrideWithValue(repo),
        evenementDetailProvider.overrideWith((ref, id) async => evenement()),
      ],
      child: MaterialApp(home: home),
    );

Finder valeurDans(String cle, String valeur) =>
    find.descendant(of: find.byKey(Key(cle)), matching: find.text(valeur));

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  group('Lecture des donnees du serveur', () {
    test('statistiques', () {
      final s = StatistiquesDetaillees.fromJson({
        'capacite': 50, 'placesReservees': 12, 'placesDisponibles': 38, 'tauxRemplissage': 24,
        'reservationsConfirmees': 5, 'reservationsAnnulees': 2, 'billetsValides': 7, 'billetsUtilises': 4,
        'billetsAnnules': 1, 'billetsExpires': 0, 'evenementTermine': false, 'participantsAbsents': 0,
        'tauxPresence': 33.3,
        'reservationsParJour': [{'instant': '2026-12-01T00:00:00', 'valeur': 5}],
        'entreesParHeure': [],
      });
      expect(s.tauxRemplissage, 24.0);
      expect(s.reservationsParJour.single.valeur, 5);
      expect(s.reservationsParJour.single.instant, DateTime(2026, 12, 1));
      expect(s.entreesParHeure, isEmpty);
    });

    test('reservation avec billets', () {
      final r = ReservationParticipant.fromJson({
        'reservationId': '5', 'participantNom': 'Sara', 'nombrePlaces': 2, 'statut': 'CONFIRMEE',
        'dateReservation': '2026-12-01T09:00:00',
        'billets': [
          {'id': '1', 'statut': 'UTILISE', 'dateValidation': '2030-01-10T18:05:00', 'siege': 'A4'},
          {'id': '2', 'statut': 'VALIDE', 'dateValidation': null, 'siege': null},
        ],
      });
      expect(r.estConfirmee, isTrue);
      expect(r.billets.first.siege, 'A4');
      expect(r.billets.last.dateValidation, isNull);
    });
  });

  group('ParticipantsController', () {
    test('charge la premiere page, recherche et filtre', () async {
      final repo = FauxSuivi(pages: [
        PageReservationsEvenement(contenu: [reservation('1', 'Sara')], page: 0, totalElements: 1, totalPages: 1),
      ]);
      final c = ParticipantsController(repo, '10');
      await pumpEventQueue();
      expect(c.state.items.single.participantNom, 'Sara');
      expect(c.state.totalElements, 1);

      await c.rechercher('  sa ');
      expect(repo.appelsReservations.last.recherche, 'sa');
      await c.filtrer('ANNULEE');
      expect(repo.appelsReservations.last.statut, 'ANNULEE');
      expect(repo.appelsReservations.last.recherche, 'sa');
      await c.filtrer(null);
      expect(repo.appelsReservations.last.statut, isNull);
    });

    test('pagination sans doublon', () async {
      final repo = FauxSuivi(pages: [
        PageReservationsEvenement(
            contenu: [reservation('1', 'Sara'), reservation('2', 'Omar')], page: 0, totalElements: 3, totalPages: 2),
        PageReservationsEvenement(
            contenu: [reservation('2', 'Omar'), reservation('3', 'Lina')], page: 1, totalElements: 3, totalPages: 2),
      ]);
      final c = ParticipantsController(repo, '10');
      await pumpEventQueue();
      expect(c.state.peutChargerPlus, isTrue);
      await c.chargerPlus();
      expect(c.state.items.map((r) => r.reservationId), ['1', '2', '3']);
      expect(c.state.peutChargerPlus, isFalse);
    });

    test('erreur serveur', () async {
      final repo = _Echec();
      final c = ParticipantsController(repo, '10');
      await pumpEventQueue();
      expect(c.state.erreur, 'Accès refusé');
      expect(c.state.items, isEmpty);
    });
  });

  group('Tableau de bord', () {
    testWidgets('affiche les chiffres reels du serveur', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxSuivi()..entrees = [HistoriqueValidation(billetId: '1', participantNom: 'Sara', dateValidation: DateTime(2030, 1, 10, 18, 5), siege: 'A4')];
      await tester.pumpWidget(appli(repo, const TableauDeBordView(evenementId: '10', titreEvenement: 'Conférence Flutter')));
      await tester.pumpAndSettle();

      expect(valeurDans('carte-capacite', '50'), findsOneWidget);
      expect(valeurDans('carte-reservees', '12'), findsOneWidget);
      expect(valeurDans('carte-disponibles', '38'), findsOneWidget);
      expect(valeurDans('carte-valides', '7'), findsOneWidget);
      expect(valeurDans('carte-presents', '4'), findsOneWidget);
      expect(valeurDans('carte-annulees', '2'), findsOneWidget);
      expect(find.text('24 %'), findsOneWidget);
      expect(find.text('33.3 %'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      // evenement non termine : pas de carte « Absents », aucune valeur inventee
      expect(find.byKey(const Key('carte-absents')), findsNothing);
      // pas de donnees dans les courbes : message, pas de barres inventees
      expect(find.text('Aucune donnée pour le moment'), findsOneWidget);
      expect(find.text('Aucune entrée enregistrée'), findsOneWidget);
    });

    testWidgets('evenement termine : la carte Absents apparait', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxSuivi(statistiquesFn: (_) async => stats(termine: true));
      await tester.pumpWidget(appli(repo, const TableauDeBordView(evenementId: '10')));
      await tester.pumpAndSettle();
      expect(valeurDans('carte-absents', '9'), findsOneWidget);
    });

    testWidgets('les courbes montrent les points reels', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxSuivi(
        statistiquesFn: (_) async => stats(
          reservationsParJour: [PointSerie(instant: DateTime(2026, 12, 1), valeur: 5)],
          entrees: [
            PointSerie(instant: DateTime(2030, 1, 10, 18), valeur: 3),
            PointSerie(instant: DateTime(2030, 1, 10, 19), valeur: 1),
          ],
        ),
      );
      await tester.pumpWidget(appli(repo, const TableauDeBordView(evenementId: '10')));
      await tester.pumpAndSettle();
      expect(find.text('18h'), findsOneWidget);
      expect(find.text('5'), findsWidgets);
      expect(find.text('Aucune donnée pour le moment'), findsNothing);
    });

    testWidgets('se rafraichit automatiquement puis s\'arrete a la fermeture', (tester) async {
      final repo = FauxSuivi();
      await tester.pumpWidget(appli(repo, const TableauDeBordView(evenementId: '10', intervalle: Duration(seconds: 10))));
      await tester.pumpAndSettle();
      expect(repo.appelsStats, 1);

      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      expect(repo.appelsStats, 2);
      expect(repo.appelsHistorique, greaterThanOrEqualTo(2));

      await tester.pumpWidget(appli(repo, const SizedBox()));
      final avant = repo.appelsStats;
      await tester.pump(const Duration(seconds: 60));
      expect(repo.appelsStats, avant, reason: 'plus aucune requete une fois l\'ecran ferme');
    });

    testWidgets('perte de connexion : les dernieres donnees restent affichees', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxSuivi(statistiquesFn: (appel) async {
        if (appel == 1) return stats();
        throw const AppException('Impossible de joindre le serveur.', ErreurType.reseau);
      });
      await tester.pumpWidget(appli(repo, const TableauDeBordView(evenementId: '10')));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(valeurDans('carte-capacite', '50'), findsOneWidget);
      expect(find.textContaining('Connexion perdue'), findsOneWidget);
    });
  });

  group('Participants', () {
    testWidgets('liste, recherche, filtre et detail', (tester) async {
      final repo = FauxSuivi(pages: [
        PageReservationsEvenement(
          contenu: [reservation('1', 'Sara'), reservation('2', 'Omar', statut: 'ANNULEE', places: 1)],
          page: 0, totalElements: 2, totalPages: 1,
        ),
      ]);
      await tester.pumpWidget(appli(repo, const ParticipantsView(evenementId: '10', titreEvenement: 'Conférence Flutter')));
      await tester.pumpAndSettle();

      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Omar'), findsOneWidget);
      expect(find.text('2 réservation(s)'), findsOneWidget);
      expect(find.text('Confirmée'), findsOneWidget);
      expect(find.text('Annulée'), findsWidgets);

      await tester.enterText(find.byKey(const Key('recherche-participants')), 'sara');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(repo.appelsReservations.last.recherche, 'sara');

      await tester.tap(find.byKey(const Key('filtre-ANNULEE')));
      await tester.pumpAndSettle();
      expect(repo.appelsReservations.last.statut, 'ANNULEE');

      await tester.tap(find.byKey(const Key('reservation-1')));
      await tester.pumpAndSettle();
      expect(find.text('Billets'), findsOneWidget);
      expect(find.text('Utilisé'), findsOneWidget);
      expect(find.text('Confirmé'), findsOneWidget);
    });

    testWidgets('aucun resultat', (tester) async {
      await tester.pumpWidget(appli(FauxSuivi(), const ParticipantsView(evenementId: '10')));
      await tester.pumpAndSettle();
      expect(find.text('Aucune réservation ne correspond.'), findsOneWidget);
    });
  });
}

class _Echec implements SuiviRepository {
  @override
  Future<StatistiquesDetaillees> statistiques(String evenementId) => throw UnimplementedError();

  @override
  Future<PageReservationsEvenement> reservations(String evenementId,
          {String? recherche, String? statut, int page = 0, int taille = 20}) =>
      Future.error(const AppException('Accès refusé', ErreurType.interdit));

  @override
  Future<List<HistoriqueValidation>> historique(String evenementId, {int limite = 50}) =>
      throw UnimplementedError();
}
