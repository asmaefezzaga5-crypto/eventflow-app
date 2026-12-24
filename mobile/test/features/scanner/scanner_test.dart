import 'dart:async';

import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/scanner/domain/entities/resultat_validation.dart';
import 'package:eventflow_mobile/features/scanner/domain/repositories/scanner_repository.dart';
import 'package:eventflow_mobile/features/scanner/presentation/widgets/erreur_camera.dart';
import 'package:eventflow_mobile/features/scanner/presentation/controllers/scanner_controller.dart';
import 'package:eventflow_mobile/features/scanner/presentation/providers/scanner_providers.dart';
import 'package:eventflow_mobile/features/scanner/presentation/screens/scanner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class FauxScannerRepository implements ScannerRepository {
  FauxScannerRepository(this.reponse);

  Future<ResultatValidation> Function(String code, String evenementId) reponse;
  final List<String> codesRecus = [];

  @override
  Future<ResultatValidation> validerBillet({required String codeQR, required String evenementId}) {
    codesRecus.add(codeQR);
    return reponse(codeQR, evenementId);
  }
}

ResultatValidation resultat(ResultatScan r, {bool accepte = false, String? nom}) =>
    ResultatValidation(accepte: accepte, resultat: r, motif: 'motif', participantNom: nom);

/// Faux scanneur : aucun acces a la camera, un bouton declenche la detection d'un code.
Widget fauxScanneur(BuildContext context, {required bool actif, required ValueChanged<String> onCode}) =>
    Center(
      child: ElevatedButton(
        onPressed: actif ? () => onCode('EF1.code.de.test') : null,
        child: const Text('Simuler un scan'),
      ),
    );

Widget appli(FauxScannerRepository repo) => ProviderScope(
      overrides: [
        scannerRepositoryProvider.overrideWithValue(repo),
        scanneurBuilderProvider.overrideWithValue(fauxScanneur),
      ],
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: const ScannerView(evenementId: '10', titreEvenement: 'Conference'),
      ),
    );

void main() {
  group('ScannerController', () {
    late ProviderContainer container;
    late FauxScannerRepository repo;

    ScannerController controleur() => container.read(scannerControllerProvider('10').notifier);
    ScannerEtat etat() => container.read(scannerControllerProvider('10'));

    void creer(Future<ResultatValidation> Function(String, String) reponse) {
      repo = FauxScannerRepository(reponse);
      container = ProviderContainer(overrides: [scannerRepositoryProvider.overrideWithValue(repo)]);
      container.listen(scannerControllerProvider('10'), (_, __) {});
      addTearDown(container.dispose);
    }

    test('resultat positif : le billet est accepte', () async {
      creer((_, __) async => resultat(ResultatScan.valide, accepte: true, nom: 'Sara'));
      await controleur().traiterCode('EF1.abc');

      final e = etat();
      expect(e, isA<ScannerResultat>());
      expect((e as ScannerResultat).resultat.accepte, isTrue);
      expect(repo.codesRecus, ['EF1.abc']);
    });

    test('resultat negatif : le billet est refuse', () async {
      creer((_, __) async => resultat(ResultatScan.dejaUtilise));
      await controleur().traiterCode('EF1.abc');

      final e = etat() as ScannerResultat;
      expect(e.resultat.accepte, isFalse);
      expect(e.resultat.resultat, ResultatScan.dejaUtilise);
    });

    test('les scans repetes pendant une validation sont ignores', () async {
      final attente = Completer<ResultatValidation>();
      creer((_, __) => attente.future);

      final premier = controleur().traiterCode('EF1.abc');
      await controleur().traiterCode('EF1.abc');
      await controleur().traiterCode('EF1.autre');
      expect(etat(), isA<ScannerEnCours>());

      attente.complete(resultat(ResultatScan.valide, accepte: true));
      await premier;

      expect(repo.codesRecus, ['EF1.abc'], reason: 'une seule validation doit partir');
      expect(etat(), isA<ScannerResultat>());
    });

    test('pas de nouveau scan tant que le resultat est affiche, puis reprise avec suivant()', () async {
      creer((_, __) async => resultat(ResultatScan.valide, accepte: true));
      await controleur().traiterCode('EF1.un');
      await controleur().traiterCode('EF1.deux');
      expect(repo.codesRecus, ['EF1.un']);

      controleur().suivant();
      expect(etat(), isA<ScannerPret>());
      await controleur().traiterCode('EF1.deux');
      expect(repo.codesRecus, ['EF1.un', 'EF1.deux']);
    });

    test('erreur GraphQL (AppException) : message affiche, nouvelle tentative possible', () async {
      creer((_, __) async => throw const AppException('Connexion impossible', ErreurType.reseau));
      await controleur().traiterCode('EF1.abc');

      expect((etat() as ScannerErreur).message, 'Connexion impossible');
      controleur().suivant();
      expect(etat(), isA<ScannerPret>());
    });

    test('erreur inattendue : message generique', () async {
      creer((_, __) async => throw StateError('boum'));
      await controleur().traiterCode('EF1.abc');
      expect((etat() as ScannerErreur).message, 'Une erreur inattendue est survenue.');
    });

    test('un code vide ou null n\'appelle pas le serveur', () async {
      creer((_, __) async => resultat(ResultatScan.valide, accepte: true));
      await controleur().traiterCode(null);
      await controleur().traiterCode('   ');
      expect(repo.codesRecus, isEmpty);
    });

    test('l\'evenement envoye est celui de la route', () async {
      String? recu;
      creer((_, ev) async {
        recu = ev;
        return resultat(ResultatScan.valide, accepte: true);
      });
      await controleur().traiterCode('EF1.abc');
      expect(recu, '10');
    });
  });

  group('ResultatValidation.fromJson', () {
    test('convertit les resultats serveur', () {
      expect(ResultatScan.depuisServeur('VALIDE'), ResultatScan.valide);
      expect(ResultatScan.depuisServeur('DEJA_UTILISE'), ResultatScan.dejaUtilise);
      expect(ResultatScan.depuisServeur('ANNULE'), ResultatScan.annule);
      expect(ResultatScan.depuisServeur('EVENEMENT_TERMINE'), ResultatScan.evenementTermine);
      expect(ResultatScan.depuisServeur('EVENEMENT_NON_AUTORISE'), ResultatScan.evenementNonAutorise);
      expect(ResultatScan.depuisServeur('INVALIDE'), ResultatScan.invalide);
      expect(ResultatScan.depuisServeur('INCONNU'), ResultatScan.invalide);
    });

    test('lit le siege et le nom sans billet obligatoire', () {
      final r = ResultatValidation.fromJson({
        'accepte': true,
        'resultat': 'VALIDE',
        'motif': 'Billet valide',
        'participantNom': 'Sara',
        'billet': {
          'id': '1',
          'statut': 'UTILISE',
          'dateValidation': null,
          'siege': {'id': '3', 'rangee': 'A', 'numero': 4, 'occupe': true},
        },
      });
      expect(r.siege!.libelle, 'A4');
      expect(r.participantNom, 'Sara');

      final sans = ResultatValidation.fromJson(
          {'accepte': false, 'resultat': 'INVALIDE', 'motif': 'x', 'participantNom': null, 'billet': null});
      expect(sans.siege, isNull);
    });
  });

  group('Erreurs camera', () {
    test('permission refusee : message explicite', () {
      expect(messageErreurCamera(MobileScannerErrorCode.permissionDenied), contains('caméra'));
      expect(messageErreurCamera(MobileScannerErrorCode.permissionDenied), contains('Réessayer'));
    });

    test('appareil non compatible et autres erreurs', () {
      expect(messageErreurCamera(MobileScannerErrorCode.unsupported), contains('ne permet pas'));
      expect(messageErreurCamera(MobileScannerErrorCode.genericError), contains('indisponible'));
    });

    testWidgets('l\'ecran d\'erreur camera propose de reessayer', (tester) async {
      var essais = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ErreurCameraView(
            code: MobileScannerErrorCode.permissionDenied,
            onReessayer: () => essais++,
          ),
        ),
      ));
      await tester.tap(find.text('Réessayer'));
      expect(essais, 1);
    });
  });

  group('ScannerView (sans camera)', () {
    testWidgets('resultat positif en vert puis scan suivant', (tester) async {
      final repo = FauxScannerRepository(
          (_, __) async => resultat(ResultatScan.valide, accepte: true, nom: 'Sara'));
      await tester.pumpWidget(appli(repo));

      await tester.tap(find.text('Simuler un scan'));
      await tester.pumpAndSettle();

      expect(find.text('Accès autorisé'), findsOneWidget);
      expect(find.text('Participant : Sara'), findsOneWidget);
      final fond = tester.widget<ColoredBox>(find.ancestor(
        of: find.text('Accès autorisé'),
        matching: find.byType(ColoredBox),
      ).first);
      expect(fond.color, Colors.green.shade700);

      await tester.tap(find.byKey(const Key('scanner-suivant')));
      await tester.pumpAndSettle();
      expect(find.text('Simuler un scan'), findsOneWidget);
    });

    testWidgets('resultat negatif en rouge, deja utilise en orange', (tester) async {
      final repo = FauxScannerRepository((_, __) async => resultat(ResultatScan.annule));
      await tester.pumpWidget(appli(repo));
      await tester.tap(find.text('Simuler un scan'));
      await tester.pumpAndSettle();
      expect(find.text('Billet annulé'), findsOneWidget);
      expect(presentationResultat(ResultatScan.annule).couleur, Colors.red.shade700);
      expect(presentationResultat(ResultatScan.invalide).couleur, Colors.red.shade700);
      expect(presentationResultat(ResultatScan.evenementNonAutorise).couleur, Colors.red.shade700);
      expect(presentationResultat(ResultatScan.dejaUtilise).couleur, Colors.orange.shade800);
    });

    testWidgets('le scanneur est desactive pendant la validation (pas de double scan)', (tester) async {
      final attente = Completer<ResultatValidation>();
      final repo = FauxScannerRepository((_, __) => attente.future);
      await tester.pumpWidget(appli(repo));

      await tester.tap(find.text('Simuler un scan'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final bouton = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
      expect(bouton.onPressed, isNull);
      expect(repo.codesRecus.length, 1);

      attente.complete(resultat(ResultatScan.valide, accepte: true));
      await tester.pumpAndSettle();
      expect(repo.codesRecus.length, 1);
    });

    testWidgets('erreur GraphQL : message et bouton Reessayer', (tester) async {
      final repo = FauxScannerRepository(
          (_, __) async => throw const AppException('Connexion impossible', ErreurType.reseau));
      await tester.pumpWidget(appli(repo));
      await tester.tap(find.text('Simuler un scan'));
      await tester.pumpAndSettle();

      expect(find.text('Connexion impossible'), findsOneWidget);
      await tester.tap(find.byKey(const Key('scanner-reessayer')));
      await tester.pumpAndSettle();
      expect(find.text('Simuler un scan'), findsOneWidget);
    });
  });
}
