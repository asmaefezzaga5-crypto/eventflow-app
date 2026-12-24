import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/domain/evenement_repository.dart';
import 'package:eventflow_mobile/features/events/presentation/creer_evenement_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_screen.dart';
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

class _FakeEvenementRepository implements EvenementRepository {
  CreationEvenementInput? dernierInput;
  AppException? erreurACreer;

  @override
  Future<List<Categorie>> categories() async => const [
        Categorie(id: '1', nom: 'Universitaire'),
        Categorie(id: '2', nom: 'Culturel'),
      ];

  @override
  Future<Evenement> creer(CreationEvenementInput input) async {
    dernierInput = input;
    if (erreurACreer != null) throw erreurACreer!;
    return Evenement(
      id: '42',
      titre: input.titre.trim(),
      description: input.description?.trim(),
      dateDebut: input.dateDebut,
      dateFin: input.dateFin,
      adresse: input.adresse?.trim(),
      ville: input.ville?.trim(),
      latitude: input.latitude,
      longitude: input.longitude,
      capacite: input.capaciteEffective,
      placesDisponibles: input.capaciteEffective,
      placesNumerotees: input.placesNumerotees,
      statut: 'EN_ATTENTE',
      categorie: const Categorie(id: '1', nom: 'Universitaire'),
      organisateurNom: 'Ilham',
    );
  }

  @override
  Future<Evenement> detail(String id) => throw UnimplementedError();

  @override
  Future<PageEvenements> rechercher(FiltreEvenements filtre, {int page = 0, int taille = 10}) async =>
      const PageEvenements(contenu: [], page: 0, totalPages: 0, totalElements: 0);

  @override
  Future<List<Evenement>> mesEvenements() async => const [];

  @override
  Future<List<Evenement>> evenementsAModerer() async => const [];

  @override
  Future<Evenement> moderer(String id, String statut) => throw UnimplementedError();
}

Widget _construireApp({
  required Utilisateur utilisateur,
  required _FakeEvenementRepository repo,
  Widget child = const CreerEvenementScreen(),
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      authProvider.overrideWith(() => _FakeAuthController(utilisateur)),
      evenementRepositoryProvider.overrideWithValue(repo),
      mesReservationsProvider.overrideWith((ref) async => const []),
    ],
    child: MaterialApp(home: child),
  );
}

Future<void> _choisirDateEtHeure(WidgetTester tester, String libelle) async {
  final champ = find.ancestor(of: find.text(libelle), matching: find.byType(InkWell));
  await tester.ensureVisible(champ);
  await tester.tap(champ);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
  });

  const organisateur = Utilisateur(
    id: '2',
    nom: 'Ilham',
    email: 'ilham@test.ma',
    role: RoleUtilisateur.organisateur,
  );
  const participant = Utilisateur(
    id: '3',
    nom: 'Sara',
    email: 'sara@test.ma',
    role: RoleUtilisateur.participant,
  );
  const admin = Utilisateur(
    id: '1',
    nom: 'Admin',
    email: 'admin@eventflow.ma',
    role: RoleUtilisateur.administrateur,
  );

  testWidgets('refuse acces a un participant sur CreerEvenementScreen', (tester) async {
    final repo = _FakeEvenementRepository();
    await tester.pumpWidget(_construireApp(utilisateur: participant, repo: repo));

    expect(find.text('Seul un organisateur autorisé peut créer un événement.'), findsOneWidget);
    expect(find.text('Titre *'), findsNothing);
  });

  testWidgets('valide les champs obligatoires avant envoi', (tester) async {
    final repo = _FakeEvenementRepository();
    await tester.pumpWidget(_construireApp(utilisateur: organisateur, repo: repo));
    await tester.pumpAndSettle();

    final bouton = find.widgetWithText(FilledButton, 'Créer l\'événement');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();

    expect(find.text('Le titre est obligatoire'), findsOneWidget);
    expect(find.text('Sélectionnez une catégorie'), findsOneWidget);
    expect(find.text('La date de début est obligatoire'), findsOneWidget);
    expect(find.text('La date de fin est obligatoire'), findsOneWidget);
    expect(find.text('La capacité doit être supérieure ou égale à 1'), findsOneWidget);
    expect(repo.dernierInput, isNull);
  });

  testWidgets('affiche les champs rangees/colonnes et calcule la capacite si places numerotees',
      (tester) async {
    final repo = _FakeEvenementRepository();
    await tester.pumpWidget(_construireApp(utilisateur: organisateur, repo: repo));
    await tester.pumpAndSettle();

    final switchTile = find.byType(SwitchListTile);
    await tester.ensureVisible(switchTile);
    await tester.tap(switchTile);
    await tester.pumpAndSettle();

    expect(find.text('Rangées (1-26) *'), findsOneWidget);
    expect(find.text('Colonnes (1-40) *'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Rangées (1-26) *'), '4');
    await tester.enterText(find.widgetWithText(TextFormField, 'Colonnes (1-40) *'), '5');
    await tester.pump();

    expect(find.text('Capacité calculée automatiquement : 20 place(s).'), findsOneWidget);
  });

  testWidgets('soumet un formulaire valide et affiche la confirmation', (tester) async {
    final repo = _FakeEvenementRepository();
    await tester.pumpWidget(_construireApp(utilisateur: organisateur, repo: repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Titre *'), 'Atelier Flutter');
    await tester.enterText(find.widgetWithText(TextFormField, 'Description'), 'Découverte mobile');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Universitaire').last);
    await tester.pumpAndSettle();

    await _choisirDateEtHeure(tester, 'Date de début *');
    await _choisirDateEtHeure(tester, 'Date de fin *');

    await tester.enterText(find.widgetWithText(TextFormField, 'Ville'), 'Tétouan');
    await tester.enterText(find.widgetWithText(TextFormField, 'Adresse'), 'FST');
    await tester.enterText(find.widgetWithText(TextFormField, 'Latitude'), '35.57');
    await tester.enterText(find.widgetWithText(TextFormField, 'Longitude'), '-5.37');
    await tester.enterText(find.widgetWithText(TextFormField, 'Capacité *'), '60');

    final bouton = find.widgetWithText(FilledButton, 'Créer l\'événement');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();

    expect(repo.dernierInput, isNotNull);
    expect(repo.dernierInput!.titre, 'Atelier Flutter');
    expect(repo.dernierInput!.capaciteEffective, 60);
    expect(find.text('Événement créé'), findsOneWidget);
    expect(find.textContaining('Atelier Flutter'), findsWidgets);
  });

  testWidgets('affiche erreur GraphQL retournee par le repository', (tester) async {
    final repo = _FakeEvenementRepository()
      ..erreurACreer = const AppException('La date de debut doit etre dans le futur', ErreurType.invalide);
    await tester.pumpWidget(_construireApp(utilisateur: organisateur, repo: repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Titre *'), 'Test erreur');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Universitaire').last);
    await tester.pumpAndSettle();

    await _choisirDateEtHeure(tester, 'Date de début *');
    await _choisirDateEtHeure(tester, 'Date de fin *');
    await tester.enterText(find.widgetWithText(TextFormField, 'Capacité *'), '20');

    final bouton = find.widgetWithText(FilledButton, 'Créer l\'événement');
    await tester.ensureVisible(bouton);
    await tester.tap(bouton);
    await tester.pumpAndSettle();

    expect(find.text('La date de debut doit etre dans le futur'), findsOneWidget);
    expect(find.text('Événement créé'), findsNothing);
  });

  testWidgets('bouton Creer visible uniquement pour organisateur sur EvenementsScreen', (tester) async {
    final repo = _FakeEvenementRepository();

    await tester.pumpWidget(_construireApp(
      utilisateur: organisateur,
      repo: repo,
      child: const EvenementsScreen(),
    ));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FloatingActionButton, 'Créer'), findsOneWidget);

    await tester.pumpWidget(_construireApp(
      utilisateur: participant,
      repo: repo,
      child: const EvenementsScreen(),
    ));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FloatingActionButton, 'Créer'), findsNothing);

    await tester.pumpWidget(_construireApp(
      utilisateur: admin,
      repo: repo,
      child: const EvenementsScreen(),
    ));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FloatingActionButton, 'Créer'), findsNothing);
  });
}
