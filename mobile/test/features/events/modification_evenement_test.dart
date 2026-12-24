import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/domain/repositories/evenement_gestion_repository.dart';
import 'package:eventflow_mobile/features/events/presentation/creer_evenement_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/providers/evenement_gestion_providers.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class FauxAuthOrganisateur extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(id: '1', nom: 'Orga', email: 'o@e.ma', role: RoleUtilisateur.organisateur),
        'jeton',
      );
}

class FauxGestionRepository implements EvenementGestionRepository {
  FauxGestionRepository({this.erreur});

  final AppException? erreur;
  final List<String> modifies = [];
  final List<CreationEvenementInput> inputs = [];

  @override
  Future<Evenement> modifier(String id, CreationEvenementInput input) async {
    if (erreur != null) throw erreur!;
    modifies.add(id);
    inputs.add(input);
    return evenement(titre: input.titre, capacite: input.capacite);
  }

  @override
  Future<void> supprimer(String id) async {}

  @override
  Future<Evenement> annuler(String id) async => evenement();
}

Evenement evenement({String titre = 'Conférence Flutter', int capacite = 50, bool numerote = false}) => Evenement(
      id: '10',
      titre: titre,
      description: 'Une journée Flutter',
      dateDebut: DateTime(2030, 1, 10, 18),
      dateFin: DateTime(2030, 1, 10, 21),
      capacite: capacite,
      placesDisponibles: 40, // 10 places deja reservees
      placesNumerotees: numerote,
      statut: 'APPROUVE',
      ville: 'Tanger',
      adresse: 'Rue du Test',
      categorie: const Categorie(id: '1', nom: 'Tech'),
    );

Future<void> afficher(WidgetTester tester, FauxGestionRepository repo, Evenement e) async {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authProvider.overrideWith(FauxAuthOrganisateur.new),
      categoriesProvider.overrideWith((ref) async => [const Categorie(id: '1', nom: 'Tech')]),
      evenementGestionRepositoryProvider.overrideWithValue(repo),
    ],
    child: MaterialApp(home: CreerEvenementScreen(evenement: e)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  testWidgets('le formulaire est prerempli avec l\'evenement existant', (tester) async {
    await afficher(tester, FauxGestionRepository(), evenement());

    expect(find.widgetWithText(TextFormField, 'Conférence Flutter'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Une journée Flutter'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Tanger'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Rue du Test'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '50'), findsOneWidget);
    expect(find.text('Enregistrer les modifications'), findsOneWidget);
    expect(find.text('Modifier l\'événement'), findsOneWidget);
  });

  testWidgets('enregistrer envoie les modifications et confirme', (tester) async {
    final repo = FauxGestionRepository();
    await afficher(tester, repo, evenement());

    await tester.enterText(find.widgetWithText(TextFormField, 'Conférence Flutter'), 'Conférence Dart');
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(repo.modifies, ['10']);
    expect(repo.inputs.single.titre, 'Conférence Dart');
    expect(repo.inputs.single.categorieId, '1');
    expect(repo.inputs.single.capacite, 50);
    expect(find.text('Événement modifié'), findsOneWidget);
    expect(find.textContaining('Conférence Dart'), findsWidgets);
  });

  testWidgets('le titre reste obligatoire', (tester) async {
    final repo = FauxGestionRepository();
    await afficher(tester, repo, evenement());

    await tester.enterText(find.widgetWithText(TextFormField, 'Conférence Flutter'), '   ');
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(find.text('Le titre est obligatoire'), findsOneWidget);
    expect(repo.modifies, isEmpty);
  });

  testWidgets('la capacite ne peut pas etre inferieure aux places deja reservees', (tester) async {
    final repo = FauxGestionRepository();
    await afficher(tester, repo, evenement());

    await tester.enterText(find.widgetWithText(TextFormField, '50'), '5');
    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(find.text('Au moins 10 (places déjà réservées)'), findsOneWidget);
    expect(repo.modifies, isEmpty);
  });

  testWidgets('une erreur du serveur est affichee sans quitter le formulaire', (tester) async {
    final repo = FauxGestionRepository(
        erreur: const AppException('Un evenement annule ou termine ne peut plus etre modifie', ErreurType.invalide));
    await afficher(tester, repo, evenement());

    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();

    expect(find.text('Un evenement annule ou termine ne peut plus etre modifie'), findsOneWidget);
    expect(find.text('Enregistrer les modifications'), findsOneWidget);
  });

  testWidgets('evenement a places numerotees : mode et capacite non modifiables', (tester) async {
    final repo = FauxGestionRepository();
    await afficher(tester, repo, evenement(numerote: true));

    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).onChanged, isNull);
    expect(find.textContaining('non modifiable'), findsOneWidget);

    await tester.tap(find.text('Enregistrer les modifications'));
    await tester.pumpAndSettle();
    expect(repo.inputs.single.placesNumerotees, isTrue);
    expect(repo.inputs.single.capacite, 50);
    expect(repo.inputs.single.nbRangees, isNull);
  });
}
