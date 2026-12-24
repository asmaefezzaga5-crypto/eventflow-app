import 'dart:async';

import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/domain/evenement_repository.dart';
import 'package:eventflow_mobile/features/events/presentation/evenement_detail_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_screen.dart';
import 'package:eventflow_mobile/features/reservations/domain/reservation.dart';
import 'package:eventflow_mobile/features/reservations/domain/reservation_repository.dart';
import 'package:eventflow_mobile/features/reservations/presentation/mes_billets_screen.dart';
import 'package:eventflow_mobile/features/reservations/presentation/reservations_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _FakeAuthController extends AuthController {
  _FakeAuthController(this._utilisateur);

  final Utilisateur _utilisateur;

  @override
  AuthState build() => AuthState.connecte(_utilisateur, 'fake-jwt');
}

class _FakeEventRepo implements EvenementRepository {
  _FakeEventRepo(this.evenements);

  final List<Evenement> evenements;

  @override
  Future<List<Categorie>> categories() async => const [Categorie(id: '1', nom: 'Universitaire')];

  @override
  Future<Evenement> creer(CreationEvenementInput input) => throw UnimplementedError();

  @override
  Future<Evenement> detail(String id) async => evenements.firstWhere((e) => e.id == id);

  @override
  Future<List<Evenement>> evenementsAModerer() async => const [];

  @override
  Future<List<Evenement>> mesEvenements() async => const [];

  @override
  Future<Evenement> moderer(String id, String statut) => throw UnimplementedError();

  @override
  Future<PageEvenements> rechercher(FiltreEvenements filtre, {int page = 0, int taille = 10}) async =>
      PageEvenements(
        contenu: evenements,
        page: 0,
        totalPages: 1,
        totalElements: evenements.length,
      );
}

class _FakeReservationRepo implements ReservationRepository {
  _FakeReservationRepo(this._eventRepo);

  final _FakeEventRepo _eventRepo;
  final List<Reservation> _reservations = [];
  final Map<String, PlanSalle> _plans = {};

  Completer<List<Reservation>>? completerMesReservations;
  AppException? erreurReserver;
  AppException? erreurAnnuler;
  AppException? erreurMesReservations;

  String? dernierEvenementId;
  int? dernierNombrePlaces;
  List<String>? derniersSiegeIds;

  void ajouterPlan(String evenementId, PlanSalle plan) => _plans[evenementId] = plan;

  void ajouterReservation(Reservation r) => _reservations.add(r);

  @override
  Future<PlanSalle?> planSalle(String evenementId) async => _plans[evenementId];

  @override
  Future<Reservation> reserver({
    required String evenementId,
    required int nombrePlaces,
    List<String>? siegeIds,
  }) async {
    dernierEvenementId = evenementId;
    dernierNombrePlaces = nombrePlaces;
    derniersSiegeIds = siegeIds;
    if (erreurReserver != null) throw erreurReserver!;

    final idx = _eventRepo.evenements.indexWhere((e) => e.id == evenementId);
    final ev = _eventRepo.evenements[idx];
    final maj = Evenement(
      id: ev.id,
      titre: ev.titre,
      dateDebut: ev.dateDebut,
      dateFin: ev.dateFin,
      capacite: ev.capacite,
      placesDisponibles: ev.placesDisponibles - nombrePlaces,
      placesNumerotees: ev.placesNumerotees,
      statut: ev.statut,
      ville: ev.ville,
      categorie: ev.categorie,
      organisateurNom: ev.organisateurNom,
    );
    _eventRepo.evenements[idx] = maj;

    final billets = List.generate(nombrePlaces, (i) {
      Siege? siege;
      if (siegeIds != null && i < siegeIds.length && _plans.containsKey(evenementId)) {
        siege = _plans[evenementId]!.sieges.firstWhere((s) => s.id == siegeIds[i]);
      }
      return Billet(
        id: '${i + 1}',
        codeQR: 'EF1.${i + 1}.sig',
        statut: 'VALIDE',
        dateEmission: DateTime.now(),
        siege: siege,
      );
    });

    final r = Reservation(
      id: '${_reservations.length + 10}',
      evenement: maj,
      nombrePlaces: nombrePlaces,
      statut: 'CONFIRMEE',
      dateReservation: DateTime.now(),
      billets: billets,
    );
    _reservations.add(r);
    return r;
  }

  @override
  Future<Reservation> annuler(String reservationId) async {
    if (erreurAnnuler != null) throw erreurAnnuler!;
    final idx = _reservations.indexWhere((r) => r.id == reservationId);
    final old = _reservations[idx];

    final evIdx = _eventRepo.evenements.indexWhere((e) => e.id == old.evenement.id);
    final ev = _eventRepo.evenements[evIdx];
    final majEv = Evenement(
      id: ev.id,
      titre: ev.titre,
      dateDebut: ev.dateDebut,
      dateFin: ev.dateFin,
      capacite: ev.capacite,
      placesDisponibles: ev.placesDisponibles + old.nombrePlaces,
      placesNumerotees: ev.placesNumerotees,
      statut: ev.statut,
      ville: ev.ville,
      categorie: ev.categorie,
      organisateurNom: ev.organisateurNom,
    );
    _eventRepo.evenements[evIdx] = majEv;

    final annulee = Reservation(
      id: old.id,
      evenement: majEv,
      nombrePlaces: old.nombrePlaces,
      statut: 'ANNULEE',
      dateReservation: old.dateReservation,
      billets: [
        for (final b in old.billets)
          Billet(
            id: b.id,
            codeQR: b.codeQR,
            statut: 'ANNULE',
            dateEmission: b.dateEmission,
            siege: b.siege,
          ),
      ],
    );
    _reservations[idx] = annulee;
    return annulee;
  }

  @override
  Future<List<Reservation>> mesReservations() async {
    if (completerMesReservations != null) return completerMesReservations!.future;
    if (erreurMesReservations != null) throw erreurMesReservations!;
    return List.unmodifiable(_reservations);
  }

  @override
  Future<List<Billet>> mesBillets() async => [
        for (final r in _reservations) ...r.billets,
      ];
}

Evenement _evt({
  String id = '1',
  String titre = 'Conférence IA',
  int placesDisponibles = 10,
  bool numerote = false,
  String statut = 'APPROUVE',
}) {
  final debut = DateTime.now().add(const Duration(days: 5));
  return Evenement(
    id: id,
    titre: titre,
    dateDebut: debut,
    dateFin: debut.add(const Duration(hours: 2)),
    capacite: 10,
    placesDisponibles: placesDisponibles,
    placesNumerotees: numerote,
    statut: statut,
    ville: 'Tétouan',
    categorie: const Categorie(id: '1', nom: 'Universitaire'),
    organisateurNom: 'Ilham',
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
  });

  const participant = Utilisateur(
    id: '7',
    nom: 'Sara',
    email: 'sara@test.ma',
    role: RoleUtilisateur.participant,
  );
  const organisateur = Utilisateur(
    id: '2',
    nom: 'Ilham',
    email: 'ilham@test.ma',
    role: RoleUtilisateur.organisateur,
  );

  testWidgets('participant peut reserver en choisissant le nombre de places puis voit Deja reserve',
      (tester) async {
    final eventRepo = _FakeEventRepo([_evt(id: '1', placesDisponibles: 10)]);
    final resRepo = _FakeReservationRepo(eventRepo);

    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(participant)),
        evenementRepositoryProvider.overrideWithValue(eventRepo),
        reservationRepositoryProvider.overrideWithValue(resRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: EvenementsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Réserver'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Réserver'));
    await tester.pumpAndSettle();

    // Passer a 2 places
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('Réserver 2 place(s)'), findsOneWidget);

    await tester.tap(find.text('Réserver 2 place(s)'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmer la réservation ?'), findsOneWidget);

    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(resRepo.dernierEvenementId, '1');
    expect(resRepo.dernierNombrePlaces, 2);
    expect(find.text('Déjà réservé'), findsOneWidget);
    expect(find.text('8 places'), findsOneWidget);
  });

  testWidgets('organisateur ne voit pas le bouton Reserver sur detail ou liste', (tester) async {
    final eventRepo = _FakeEventRepo([_evt(id: '1')]);
    final resRepo = _FakeReservationRepo(eventRepo);

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(organisateur)),
        evenementRepositoryProvider.overrideWithValue(eventRepo),
        reservationRepositoryProvider.overrideWithValue(resRepo),
      ],
      child: const MaterialApp(home: EvenementDetailScreen(id: '1')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Réserver'), findsNothing);
  });

  testWidgets('places numerotees : selection de sieges sur plan de salle et envoi siegeIds',
      (tester) async {
    final eventRepo = _FakeEventRepo([_evt(id: '5', placesDisponibles: 4, numerote: true)]);
    final resRepo = _FakeReservationRepo(eventRepo)
      ..ajouterPlan(
        '5',
        const PlanSalle(
          nbRangees: 2,
          nbColonnes: 2,
          sieges: [
            Siege(id: '11', rangee: 'A', numero: 1, occupe: false),
            Siege(id: '12', rangee: 'A', numero: 2, occupe: true),
            Siege(id: '13', rangee: 'B', numero: 1, occupe: false),
            Siege(id: '14', rangee: 'B', numero: 2, occupe: false),
          ],
        ),
      );

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(participant)),
        evenementRepositoryProvider.overrideWithValue(eventRepo),
        reservationRepositoryProvider.overrideWithValue(resRepo),
      ],
      child: const MaterialApp(home: EvenementDetailScreen(id: '5')),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Réserver'));
    await tester.pumpAndSettle();

    // Selectionner le siege B2 (id '14')
    await tester.tap(find.text('2').last);
    await tester.pump();
    expect(find.text('B2'), findsOneWidget);

    await tester.tap(find.text('Réserver 1 place(s)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(resRepo.derniersSiegeIds, ['14']);
    expect(find.text('Déjà réservé'), findsOneWidget);
  });

  testWidgets('erreur GraphQL lors de la reservation est affichee dans la feuille', (tester) async {
    final eventRepo = _FakeEventRepo([_evt(id: '1')]);
    final resRepo = _FakeReservationRepo(eventRepo)
      ..erreurReserver = const AppException(
        'Vous avez deja une reservation confirmee pour cet evenement',
        ErreurType.invalide,
      );

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(participant)),
        evenementRepositoryProvider.overrideWithValue(eventRepo),
        reservationRepositoryProvider.overrideWithValue(resRepo),
      ],
      child: const MaterialApp(home: EvenementDetailScreen(id: '1')),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Réserver'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Réserver 1 place(s)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmer'));
    await tester.pumpAndSettle();

    expect(
      find.text('Vous avez deja une reservation confirmee pour cet evenement'),
      findsOneWidget,
    );
  });

  testWidgets('MesBilletsScreen : etats chargement, vide, erreur, affichage et annulation',
      (tester) async {
    final ev = _evt(id: '1', placesDisponibles: 8);
    final eventRepo = _FakeEventRepo([ev]);
    final completer = Completer<List<Reservation>>();
    final resRepo = _FakeReservationRepo(eventRepo)..completerMesReservations = completer;

    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(participant)),
        evenementRepositoryProvider.overrideWithValue(eventRepo),
        reservationRepositoryProvider.overrideWithValue(resRepo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: MesBilletsScreen()),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Etat vide
    resRepo.completerMesReservations = null;
    completer.complete(const []);
    await tester.pumpAndSettle();
    expect(find.text('Vous n\'avez pas encore de réservation.'), findsOneWidget);

    // Etat erreur
    resRepo.erreurMesReservations = const AppException('Erreur réseau', ErreurType.reseau);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('Erreur réseau'), findsOneWidget);

    // Reservation confirmee avec siege
    resRepo.erreurMesReservations = null;
    resRepo.ajouterReservation(Reservation(
      id: '99',
      evenement: ev,
      nombrePlaces: 2,
      statut: 'CONFIRMEE',
      dateReservation: DateTime.now(),
      billets: [
        Billet(
          id: '1',
          codeQR: 'EF1.1.abc',
          statut: 'VALIDE',
          dateEmission: DateTime.now(),
          siege: const Siege(id: '11', rangee: 'A', numero: 1, occupe: true),
        ),
      ],
    ));
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(find.text('Conférence IA'), findsOneWidget);
    expect(find.text('Confirmée'), findsOneWidget);
    expect(find.text('Siège A1'), findsOneWidget);
    expect(find.text('Annuler la réservation'), findsOneWidget);

    // Annulation avec confirmation
    await tester.tap(find.text('Annuler la réservation'));
    await tester.pumpAndSettle();
    expect(find.text('Annuler la réservation ?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Annuler la réservation'));
    await tester.pumpAndSettle();

    expect(find.text('Annulée'), findsOneWidget);
    expect(eventRepo.evenements.first.placesDisponibles, 10);
  });
}
