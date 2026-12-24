import 'dart:async';
import 'dart:io';

import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/core/graphql_service.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/certificats/data/datasources/certificat_pdf_datasource.dart';
import 'package:eventflow_mobile/features/certificats/domain/entities/certificat.dart';
import 'package:eventflow_mobile/features/certificats/domain/numero_certificat.dart';
import 'package:eventflow_mobile/features/certificats/domain/repositories/certificat_repository.dart';
import 'package:eventflow_mobile/features/certificats/presentation/providers/certificat_providers.dart';
import 'package:eventflow_mobile/features/certificats/presentation/screens/certificat_detail_screen.dart';
import 'package:eventflow_mobile/features/certificats/presentation/screens/mes_certificats_screen.dart';
import 'package:eventflow_mobile/features/certificats/presentation/screens/verification_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:qr_flutter/qr_flutter.dart';

class FauxAuth extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(id: '2', nom: 'Sara', email: 's@e.ma', role: RoleUtilisateur.participant),
        'jeton',
      );
}

class FauxRepo implements CertificatRepository {
  FauxRepo({this.liste, this.verification});

  final Future<List<Certificat>> Function()? liste;
  final VerificationCertificat? verification;

  @override
  Future<List<Certificat>> mesCertificats() => liste!();

  @override
  Future<VerificationCertificat> verifier(String numero) async => verification!;
}

final certificat = Certificat(
  numero: 'CERT-1',
  dateGeneration: DateTime(2026, 12, 2),
  participantNom: 'Sara',
  evenementTitre: 'Conférence Flutter',
  evenementDate: DateTime(2026, 12, 1, 18),
  ville: 'Tanger',
);

Widget application(Widget ecran, CertificatRepository repo) => ProviderScope(
      overrides: [
        authProvider.overrideWith(FauxAuth.new),
        tokenProvider.overrideWith((ref) => 'jeton'),
        certificatRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(home: ecran),
    );

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  testWidgets('liste des certificats', (tester) async {
    await tester.pumpWidget(application(
        const MesCertificatsScreen(), FauxRepo(liste: () async => [certificat])));
    await tester.pumpAndSettle();
    expect(find.text('Conférence Flutter'), findsOneWidget);
    expect(find.textContaining('CERT-1'), findsOneWidget);
  });

  testWidgets('liste vide', (tester) async {
    await tester.pumpWidget(
        application(const MesCertificatsScreen(), FauxRepo(liste: () async => [])));
    await tester.pumpAndSettle();
    expect(find.text('Vous n\'avez pas encore de certificat.'), findsOneWidget);
  });

  testWidgets('chargement', (tester) async {
    final attente = Completer<List<Certificat>>();
    await tester.pumpWidget(
        application(const MesCertificatsScreen(), FauxRepo(liste: () => attente.future)));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('erreur reseau', (tester) async {
    await tester.pumpWidget(application(
      const MesCertificatsScreen(),
      FauxRepo(liste: () async => throw const AppException('Hors ligne', ErreurType.reseau)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Hors ligne'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('detail', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(application(const CertificatDetailScreen(numero: 'CERT-1'),
        FauxRepo(liste: () async => [certificat])));
    await tester.pumpAndSettle();
    expect(find.text('Sara'), findsOneWidget);
    expect(find.text('Tanger'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  for (final valide in [true, false]) {
    testWidgets('verification, valide = $valide', (tester) async {
      await tester.pumpWidget(application(
        const VerificationScreen(),
        FauxRepo(
          verification: VerificationCertificat(
              valide: valide, numero: 'CERT-1', participantNom: 'Sara'),
        ),
      ));
      await tester.enterText(find.byKey(const Key('numero-certificat')), 'CERT-1');
      await tester.tap(find.byKey(const Key('verifier')));
      await tester.pumpAndSettle();
      expect(find.text(valide ? 'Certificat authentique' : 'Certificat invalide'), findsOneWidget);
      expect(find.textContaining('Sara'), valide ? findsOneWidget : findsNothing);
    });
  }

  test('numero extrait d\'un QR code', () {
    expect(numeroDepuis(' CERT-1 '), 'CERT-1');
    expect(numeroDepuis('https://x.ma/verifier/CERT-1'), 'CERT-1');
    expect(numeroDepuis('https://x.ma/v?numero=CERT-1'), 'CERT-1');
    expect(numeroDepuis('https://x.ma/api/certificats/CERT-1/pdf'), 'CERT-1');
  });

  group('telechargement PDF', () {
    late Directory dossier;

    setUp(() async => dossier = await Directory.systemTemp.createTemp('cert'));
    tearDown(() async => dossier.delete(recursive: true));

    Future<File> telecharger(http.Client client) =>
        CertificatPdfDatasource(client, 'http://serveur').telecharger(
          numero: 'CERT-1',
          token: 'jeton',
          destination: File('${dossier.path}/c.pdf'),
        );

    test('reussi, avec le jeton JWT', () async {
      final fichier = await telecharger(MockClient((requete) async {
        expect(requete.url.path, '/api/certificats/CERT-1/pdf');
        expect(requete.headers['Authorization'], 'Bearer jeton');
        return http.Response('%PDF-1.7 contenu', 200);
      }));
      expect(await fichier.readAsString(), startsWith('%PDF'));
    });

    for (final (statut, type) in [
      (401, ErreurType.nonAuthentifie),
      (403, ErreurType.interdit),
      (500, ErreurType.serveur),
    ]) {
      test('HTTP $statut', () async {
        await expectLater(
          telecharger(MockClient((_) async => http.Response('', statut))),
          throwsA(isA<AppException>().having((e) => e.type, 'type', type)),
        );
        expect(dossier.listSync(), isEmpty);
      });
    }

    test('interrompu : aucun fichier partiel', () async {
      final client = MockClient.streaming((_, _) async => http.StreamedResponse(
            Stream.value('%PDF'.codeUnits),
            200,
            contentLength: 100,
          ));
      await expectLater(
        telecharger(client),
        throwsA(isA<AppException>().having((e) => e.type, 'type', ErreurType.reseau)),
      );
      expect(dossier.listSync(), isEmpty);
    });
  });
}
