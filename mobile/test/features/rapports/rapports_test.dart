import 'dart:async';
import 'dart:io';

import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/core/graphql_service.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/certificats/data/datasources/certificat_pdf_datasource.dart';
import 'package:eventflow_mobile/features/certificats/data/datasources/fichier_service.dart';
import 'package:eventflow_mobile/features/certificats/presentation/providers/certificat_providers.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/rapports/domain/entities/rapport.dart';
import 'package:eventflow_mobile/features/rapports/domain/repositories/rapport_repository.dart';
import 'package:eventflow_mobile/features/rapports/presentation/providers/rapport_providers.dart';
import 'package:eventflow_mobile/features/rapports/presentation/screens/apercu_rapport_screen.dart';
import 'package:eventflow_mobile/features/rapports/presentation/screens/rapports_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';

class FauxAuth extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(id: '1', nom: 'Ilham', email: 'i@e.ma', role: RoleUtilisateur.organisateur),
        'jeton',
      );
}

class FauxRepo implements RapportRepository {
  FauxRepo({this.liste});

  final Future<List<Rapport>> Function()? liste;
  TypeRapport? genere;

  @override
  Future<List<Rapport>> historique() => liste?.call() ?? Future.value([rapport]);

  @override
  Future<Rapport> generer(String evenementId, TypeRapport type) async {
    genere = type;
    return rapport;
  }

  @override
  Future<Rapport> genererGlobal(DateTime debut, DateTime fin) async => rapport;

  @override
  Future<void> supprimer(String id) async {}
}

class FauxFichiers extends FichierService {
  const FauxFichiers(this.dossier);

  final Directory dossier;

  @override
  Future<Directory> dossierTravail() async => dossier;
}

final rapport = Rapport(
  id: '7',
  type: TypeRapport.general,
  nomFichier: 'rapport-general.pdf',
  auteurNom: 'Ilham',
  dateGeneration: DateTime(2026, 12, 23),
  urlPdf: '/api/rapports/7/pdf',
  evenementTitre: 'Forum IA',
);

final evenement = Evenement(
  id: '10',
  titre: 'Forum IA',
  dateDebut: DateTime(2026, 12, 1),
  dateFin: DateTime(2026, 12, 2),
  ville: 'Tanger',
  capacite: 50,
  placesDisponibles: 10,
  placesNumerotees: false,
  statut: 'APPROUVE',
);

Widget application(Widget ecran, RapportRepository repo) => ProviderScope(
      overrides: [
        authProvider.overrideWith(FauxAuth.new),
        tokenProvider.overrideWith((ref) => 'jeton'),
        rapportRepositoryProvider.overrideWithValue(repo),
        mesEvenementsProvider.overrideWith((ref) async => [evenement]),
        lecteurPdfProvider.overrideWithValue((chemin) => Text('apercu $chemin')),
      ],
      child: MaterialApp(home: ecran),
    );

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  testWidgets('evenements, choix du type et generation', (tester) async {
    final repo = FauxRepo();
    await tester.pumpWidget(application(const RapportsScreen(), repo));
    await tester.pumpAndSettle();
    expect(find.text('Forum IA'), findsOneWidget);

    await tester.tap(find.byKey(const Key('generer-10')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rapport de fréquentation'));
    await tester.tap(find.byKey(const Key('confirmer-generation')));
    await tester.pumpAndSettle();

    expect(repo.genere, TypeRapport.frequentation);
    expect(find.text('Rapport général'), findsOneWidget); // historique affiche
  });

  testWidgets('chargement de l\'historique', (tester) async {
    final attente = Completer<List<Rapport>>();
    await tester.pumpWidget(
        application(const RapportsScreen(), FauxRepo(liste: () => attente.future)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Historique'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  for (final (nom, erreur) in [
    ('erreur reseau', const AppException('Hors ligne', ErreurType.reseau)),
    ('acces refuse', const AppException('Accès refusé', ErreurType.interdit)),
  ]) {
    testWidgets(nom, (tester) async {
      await tester.pumpWidget(application(
          const RapportsScreen(), FauxRepo(liste: () async => throw erreur)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Historique'));
      await tester.pumpAndSettle();
      expect(find.text(erreur.message), findsOneWidget);
    });
  }

  testWidgets('previsualisation', (tester) async {
    await tester.pumpWidget(application(
        const ApercuRapportScreen(titre: 'Aperçu', chemin: 'r.pdf'), FauxRepo()));
    expect(find.text('apercu r.pdf'), findsOneWidget);
  });

  for (final statut in [200, 403, 404]) {
    test('telechargement, HTTP $statut', () async {
      final dossier = await Directory.systemTemp.createTemp('rapport');
      addTearDown(() => dossier.delete(recursive: true));
      final client = MockClient((requete) async {
        expect(requete.url.path, '/api/rapports/7/pdf');
        return http.Response('%PDF-1.7', statut);
      });
      final conteneur = ProviderContainer(overrides: [
        authProvider.overrideWith(FauxAuth.new),
        tokenProvider.overrideWith((ref) => 'jeton'),
        fichierServiceProvider.overrideWithValue(FauxFichiers(dossier)),
        certificatPdfDatasourceProvider
            .overrideWithValue(CertificatPdfDatasource(client, 'http://serveur')),
      ]);
      addTearDown(conteneur.dispose);

      await conteneur.read(pdfRapportProvider('7').notifier).telecharger(rapport);
      final etat = conteneur.read(pdfRapportProvider('7'));

      expect(etat.fichier != null, statut == 200);
      expect(etat.erreur != null, statut != 200);
    });
  }
}
