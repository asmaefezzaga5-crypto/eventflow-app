import 'dart:async';

import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/core/router.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/domain/evenement_repository.dart';
import 'package:eventflow_mobile/features/events/presentation/creer_evenement_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/events/presentation/mes_evenements_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/moderation_evenements_screen.dart';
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

class _InMemoryEvenementRepository implements EvenementRepository {
  final List<Evenement> _store = [];
  Completer<List<Evenement>>? completerMesEvenements;
  AppException? erreurMesEvenements;
  AppException? erreurAModerer;
  AppException? erreurModerer;

  void ajouter(Evenement e) => _store.add(e);

  @override
  Future<List<Categorie>> categories() async => const [
        Categorie(id: '1', nom: 'Universitaire'),
      ];

  @override
  Future<Evenement> creer(CreationEvenementInput input) async {
    final e = Evenement(
      id: '${_store.length + 100}',
      titre: input.titre.trim(),
      dateDebut: input.dateDebut,
      dateFin: input.dateFin,
      capacite: input.capaciteEffective,
      placesDisponibles: input.capaciteEffective,
      placesNumerotees: input.placesNumerotees,
      statut: 'EN_ATTENTE',
      categorie: const Categorie(id: '1', nom: 'Universitaire'),
      organisateurNom: 'Ilham',
    );
    _store.add(e);
    return e;
  }

  @override
  Future<Evenement> detail(String id) async => _store.firstWhere((e) => e.id == id);

  @override
  Future<PageEvenements> rechercher(FiltreEvenements filtre, {int page = 0, int taille = 10}) async {
    final approuves = _store.where((e) => e.statut == 'APPROUVE').toList();
    return PageEvenements(
      contenu: approuves,
      page: 0,
      totalPages: 1,
      totalElements: approuves.length,
    );
  }

  @override
  Future<List<Evenement>> mesEvenements() async {
    if (completerMesEvenements != null) {
      return completerMesEvenements!.future;
    }
    if (erreurMesEvenements != null) throw erreurMesEvenements!;
    return List.unmodifiable(_store);
  }

  @override
  Future<List<Evenement>> evenementsAModerer() async {
    if (erreurAModerer != null) throw erreurAModerer!;
    return _store.where((e) => e.statut == 'EN_ATTENTE').toList();
  }

  @override
  Future<Evenement> moderer(String id, String statut) async {
    if (erreurModerer != null) throw erreurModerer!;
    final idx = _store.indexWhere((e) => e.id == id);
    final old = _store[idx];
    final updated = Evenement(
      id: old.id,
      titre: old.titre,
      dateDebut: old.dateDebut,
      dateFin: old.dateFin,
      capacite: old.capacite,
      placesDisponibles: old.placesDisponibles,
      placesNumerotees: old.placesNumerotees,
      statut: statut,
      categorie: old.categorie,
      organisateurNom: old.organisateurNom,
    );
    _store[idx] = updated;
    return updated;
  }
}

Evenement _evt(String id, String titre, String statut) {
  final debut = DateTime(2027, 2, 10, 18, 0);
  return Evenement(
    id: id,
    titre: titre,
    dateDebut: debut,
    dateFin: debut.add(const Duration(hours: 2)),
    capacite: 50,
    placesDisponibles: 50,
    placesNumerotees: false,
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
    id: '10',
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
  const admin = Utilisateur(
    id: '1',
    nom: 'Admin',
    email: 'admin@eventflow.ma',
    role: RoleUtilisateur.administrateur,
  );

  testWidgets('organisateur voit ses evenements de tous statuts sur MesEvenementsScreen',
      (tester) async {
    final repo = _InMemoryEvenementRepository()
      ..ajouter(_evt('1', 'Evt Attente', 'EN_ATTENTE'))
      ..ajouter(_evt('2', 'Evt Approuve', 'APPROUVE'))
      ..ajouter(_evt('3', 'Evt Masque', 'MASQUE'))
      ..ajouter(_evt('4', 'Evt Annule', 'ANNULE'))
      ..ajouter(_evt('5', 'Evt Termine', 'TERMINE'));

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(organisateur)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(home: MesEvenementsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Evt Attente'), findsOneWidget);
    expect(find.text('En attente'), findsOneWidget);
    expect(find.text('Evt Approuve'), findsOneWidget);
    expect(find.text('Approuvé'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Evt Masque'), 300);
    expect(find.text('Evt Masque'), findsOneWidget);
    expect(find.text('Masqué'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Evt Annule'), 300);
    expect(find.text('Evt Annule'), findsOneWidget);
    expect(find.text('Annulé'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Evt Termine'), 300);
    expect(find.text('Evt Termine'), findsOneWidget);
    expect(find.text('Terminé'), findsOneWidget);
  });

  testWidgets('etats chargement, vide et erreur fonctionnent sur MesEvenementsScreen',
      (tester) async {
    final completer = Completer<List<Evenement>>();
    final repo = _InMemoryEvenementRepository()..completerMesEvenements = completer;

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(organisateur)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(home: MesEvenementsScreen()),
    ));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    repo.completerMesEvenements = null;
    completer.complete(const []);
    await tester.pumpAndSettle();
    expect(find.text('Vous n\'avez pas encore créé d\'événement.'), findsOneWidget);

    repo.erreurMesEvenements = const AppException('Erreur réseau test', ErreurType.reseau);
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.text('Erreur réseau test'), findsOneWidget);
  });

  testWidgets('creation evenement invalide mesEvenementsProvider et apparait en EN_ATTENTE',
      (tester) async {
    final repo = _InMemoryEvenementRepository();
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(organisateur)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    expect(await container.read(mesEvenementsProvider.future), isEmpty);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: CreerEvenementScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Titre *'), 'Nouveau Forum');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Universitaire').last);
    await tester.pumpAndSettle();

    for (final libelle in ['Date de début *', 'Date de fin *']) {
      final champ = find.ancestor(of: find.text(libelle), matching: find.byType(InkWell));
      await tester.ensureVisible(champ);
      await tester.tap(champ);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.widgetWithText(TextFormField, 'Capacité *'), '30');
    final bouton = find.widgetWithText(FilledButton, 'Créer l\'événement');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Terminer'));
    await tester.pumpAndSettle();

    final liste = await container.read(mesEvenementsProvider.future);
    expect(liste, hasLength(1));
    expect(liste.first.titre, 'Nouveau Forum');
    expect(liste.first.statut, 'EN_ATTENTE');
  });

  testWidgets('moderation admin : approuver publie dans liste publique, masquer laisse absent',
      (tester) async {
    final repo = _InMemoryEvenementRepository()
      ..ajouter(_evt('1', 'Conférence Approuvable', 'EN_ATTENTE'))
      ..ajouter(_evt('2', 'Conférence Masquable', 'EN_ATTENTE'));

    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(admin)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: ModerationEvenementsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Conférence Approuvable'), findsOneWidget);
    expect(find.text('Conférence Masquable'), findsOneWidget);

    // Approuver le premier
    await tester.tap(find.widgetWithText(FilledButton, 'Approuver').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Approuver').last);
    await tester.pumpAndSettle();

    expect(find.text('Conférence Approuvable'), findsNothing);
    expect(container.read(evenementsListeProvider).items.map((e) => e.titre),
        contains('Conférence Approuvable'));

    // Masquer le second
    await tester.tap(find.widgetWithText(OutlinedButton, 'Masquer').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Masquer'));
    await tester.pumpAndSettle();

    expect(find.text('Conférence Masquable'), findsNothing);
    expect(find.text('Aucun événement en attente de modération.'), findsOneWidget);
    expect(container.read(evenementsListeProvider).items.map((e) => e.titre),
        isNot(contains('Conférence Masquable')));
  });

  testWidgets('participant bloque sur routes /mes-evenements et /moderation et onglets par role',
      (tester) async {
    final repo = _InMemoryEvenementRepository();

    // 1. Participant : onglet Billets + redirection si acces /mes-evenements ou /moderation
    final containerPart = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(participant)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(containerPart.dispose);

    final routerPart = containerPart.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: containerPart,
      child: MaterialApp.router(routerConfig: routerPart),
    ));
    await _pomper(tester);

    expect(find.text('Billets'), findsOneWidget);
    expect(find.text('Mes événements'), findsNothing);
    expect(find.text('Modération'), findsNothing);

    routerPart.go('/mes-evenements');
    await _pomper(tester);
    expect(routerPart.routeInformationProvider.value.uri.path, '/evenements');

    routerPart.go('/moderation');
    await _pomper(tester);
    expect(routerPart.routeInformationProvider.value.uri.path, '/evenements');

    // 2. Organisateur : onglet Mes evenements + redirection si acces /moderation
    final containerOrg = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(organisateur)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(containerOrg.dispose);

    final routerOrg = containerOrg.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      key: UniqueKey(),
      container: containerOrg,
      child: MaterialApp.router(routerConfig: routerOrg),
    ));
    await _pomper(tester);

    expect(find.text('Mes événements'), findsOneWidget);
    routerOrg.go('/moderation');
    await _pomper(tester);
    expect(routerOrg.routeInformationProvider.value.uri.path, '/evenements');

    // 3. Administrateur : onglet Moderation + redirection si acces /mes-evenements
    final containerAdmin = ProviderContainer(
      overrides: [
        authProvider.overrideWith(() => _FakeAuthController(admin)),
        evenementRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(containerAdmin.dispose);

    final routerAdmin = containerAdmin.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      key: UniqueKey(),
      container: containerAdmin,
      child: MaterialApp.router(routerConfig: routerAdmin),
    ));
    await _pomper(tester);

    expect(find.text('Modération'), findsOneWidget);
    routerAdmin.go('/mes-evenements');
    await _pomper(tester);
    expect(routerAdmin.routeInformationProvider.value.uri.path, '/evenements');
  });
}

/// L'accueil charge des donnees (spinners) : pumpAndSettle ne se terminerait jamais.
Future<void> _pomper(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
