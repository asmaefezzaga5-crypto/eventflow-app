
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/reservations/domain/reservation.dart';
import 'package:eventflow_mobile/features/tickets/presentation/screens/billet_detail_screen.dart';
import 'package:eventflow_mobile/features/reservations/presentation/mes_billets_screen.dart';
import 'package:eventflow_mobile/features/reservations/presentation/reservations_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:qr_flutter/qr_flutter.dart';

const codeSecret = 'EF1.aGVsbG8gd29ybGQ.c2lnbmF0dXJlLXNlY3JldGU';

class FauxAuthParticipant extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(
          id: '2',
          nom: 'Sara',
          email: 's@e.ma',
          role: RoleUtilisateur.participant,
        ),
        'jeton',
      );
}

Evenement evenement() => Evenement(
      id: '10',
      titre: 'Conférence Flutter',
      dateDebut: DateTime(2030, 1, 10, 18),
      dateFin: DateTime(2030, 1, 10, 21),
      capacite: 50,
      placesDisponibles: 40,
      placesNumerotees: false,
      statut: 'APPROUVE',
      ville: 'Tanger',
    );

Billet billet(String id, String statut, {DateTime? validation}) => Billet(
      id: id,
      codeQR: codeSecret,
      statut: statut,
      dateEmission: DateTime(2026, 12, 1),
      dateValidation: validation,
      evenement: evenement(),
    );

Reservation reservation(List<Billet> billets) => Reservation(
      id: '5',
      evenement: evenement(),
      nombrePlaces: billets.length,
      statut: 'CONFIRMEE',
      dateReservation: DateTime(2026, 12, 1),
      billets: billets,
    );

Widget detail(String billetId, List<Billet> billets) => ProviderScope(
      overrides: [
        mesBilletsProvider.overrideWith((ref) async => billets),
        mesReservationsProvider.overrideWith((ref) async => [reservation(billets)]),
      ],
      child: MaterialApp(
        home: BilletDetailScreen(billetId: billetId),
      ),
    );

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  group('Detail du billet', () {
    testWidgets('billet confirme : vrai QR code, jamais le code en texte',
        (tester) async {
      await tester.pumpWidget(
        detail('1', [billet('1', 'VALIDE'), billet('2', 'VALIDE')]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('EF1.'), findsNothing);
      expect(find.textContaining('signature'), findsNothing);
      expect(find.text('Confirmé'), findsOneWidget);
      expect(find.text('Conférence Flutter'), findsOneWidget);
      expect(find.text('Réservation de 2 place(s)'), findsOneWidget);
    });

    testWidgets('le QR code peut etre affiche en plein ecran puis ferme',
        (tester) async {
          tester.view.physicalSize = const Size(1200, 1600);
          tester.view.devicePixelRatio = 1;

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        detail('1', [billet('1', 'VALIDE')]),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('qr-plein-ecran')),
      );
      await tester.tap(find.byKey(const Key('qr-plein-ecran')));
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNWidgets(2));

      await tester.tap(find.byKey(const Key('qr-fermer')));
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsOneWidget);

      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    });

    testWidgets('billet utilise : pas de QR code', (tester) async {
      await tester.pumpWidget(
        detail(
          '1',
          [
            billet(
              '1',
              'UTILISE',
              validation: DateTime(2030, 1, 10, 18, 5),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Utilisé'), findsOneWidget);
      expect(
        find.text("Ce billet a déjà été scanné à l'entrée."),
        findsOneWidget,
      );
    });

    testWidgets('billet annule : pas de QR code', (tester) async {
      await tester.pumpWidget(
        detail('1', [billet('1', 'ANNULE')]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Annulé'), findsOneWidget);
    });

    testWidgets('billet expire : pas de QR code', (tester) async {
      await tester.pumpWidget(
        detail('1', [billet('1', 'EXPIRE')]),
      );
      await tester.pumpAndSettle();

      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Expiré'), findsOneWidget);
    });

    testWidgets('billet inconnu', (tester) async {
      await tester.pumpWidget(
        detail('99', [billet('1', 'VALIDE')]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Billet introuvable.'), findsOneWidget);
    });
  });

  group('Mes billets', () {
    testWidgets(
      "le code QR brut n'est plus affiche en texte et le statut est lisible",
      (tester) async {
        final billets = [
          billet('1', 'VALIDE'),
          billet('2', 'UTILISE'),
          billet('3', 'ANNULE'),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authProvider.overrideWith(FauxAuthParticipant.new),
              mesReservationsProvider.overrideWith(
                (ref) async => [reservation(billets)],
              ),
              mesBilletsProvider.overrideWith(
                (ref) async => billets,
              ),
            ],
            child: const MaterialApp(
              home: MesBilletsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.textContaining('EF1.'), findsNothing);
        expect(find.text('Confirmé'), findsOneWidget);
        expect(find.text('Utilisé'), findsOneWidget);
        expect(find.text('Annulé'), findsOneWidget);
        expect(find.byKey(const Key('billet-1')), findsOneWidget);
      },
    );
  });
  
}

