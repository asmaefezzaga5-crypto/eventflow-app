import 'dart:io';

import 'package:eventflow_mobile/core/cache_service.dart';
import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/core/graphql_service.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/reservations/data/reservation_repository_impl.dart';
import 'package:eventflow_mobile/features/reservations/domain/reservation.dart';
import 'package:eventflow_mobile/features/reservations/presentation/mes_billets_screen.dart';
import 'package:eventflow_mobile/features/reservations/presentation/reservations_providers.dart';
import 'package:eventflow_mobile/features/tickets/presentation/screens/billet_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

const codeSecret = 'EF1.aGVsbG8gd29ybGQ.c2lnbmF0dXJlLXNlY3JldGU';

final Map<String, dynamic> evenementJson = {
  'id': '10', 'titre': 'Conférence Flutter', 'description': null,
  'dateDebut': '2030-01-10T18:00:00', 'dateFin': '2030-01-10T21:00:00',
  'adresse': null, 'ville': 'Tanger', 'latitude': null, 'longitude': null,
  'capacite': 50, 'placesDisponibles': 40, 'image': null, 'placesNumerotees': false,
  'statut': 'APPROUVE', 'categorie': null, 'organisateur': {'id': '1', 'nom': 'Orga'},
};

Map<String, dynamic> billetJson(String id) => {
      'id': id, 'codeQR': codeSecret, 'statut': 'VALIDE',
      'dateEmission': '2026-12-01T10:00:00', 'dateValidation': null, 'siege': null,
      'evenement': evenementJson,
    };

/// Faux client GraphQL : repond avec des billets, ou comme si le reseau etait coupe.
class FauxGql implements GraphQlService {
  FauxGql({required this.billetId});

  final String billetId;
  bool reseauCoupe = false;

  @override
  VoidCallback? get onSessionExpiree => null;

  @override
  Future<Map<String, dynamic>> query(String document, [Map<String, dynamic> variables = const {}]) async {
    if (reseauCoupe) throw const AppException('Impossible de joindre le serveur.', ErreurType.reseau);
    return {
      'mesBillets': [billetJson(billetId)],
      'mesReservations': [
        {
          'id': '5', 'nombrePlaces': 1, 'statut': 'CONFIRMEE', 'dateReservation': '2026-12-01T10:00:00',
          'evenement': evenementJson, 'billets': [billetJson(billetId)],
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> mutate(String document, [Map<String, dynamic> variables = const {}]) =>
      throw UnimplementedError();
}

class FauxAuthParticipant extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(id: '2', nom: 'Sara', email: 's@e.ma', role: RoleUtilisateur.participant),
        'jeton',
      );
}

Evenement evenement() => Evenement(
      id: '10', titre: 'Conférence Flutter', dateDebut: DateTime(2030, 1, 10, 18), dateFin: DateTime(2030, 1, 10, 21),
      capacite: 50, placesDisponibles: 40, placesNumerotees: false, statut: 'APPROUVE', ville: 'Tanger',
    );

Billet billet() => Billet(
      id: '1', codeQR: codeSecret, statut: 'VALIDE', dateEmission: DateTime(2026, 12, 1), evenement: evenement(),
    );

void main() {
  late Directory dossier;

  setUpAll(() async => initializeDateFormatting('fr'));

  setUp(() async {
    dossier = Directory.systemTemp.createTempSync('eventflow_cache_');
    Hive.init(dossier.path);
    await Hive.openBox<String>(CacheService.nomBoite);
  });

  tearDown(() async {
    await Hive.close();
    dossier.deleteSync(recursive: true);
  });

  group('Cache des billets', () {
    test('une lecture reussie alimente le cache puis hors connexion on relit le cache', () async {
      final gql = FauxGql(billetId: '1');
      final signaux = <bool>[];
      final repo = ReservationRepositoryImpl(gql, CacheService(), utilisateurId: '7', onHorsConnexion: signaux.add);

      expect((await repo.mesBillets()).single.id, '1');
      expect(signaux, [false]);

      gql.reseauCoupe = true;
      final horsLigne = await repo.mesBillets();
      expect(horsLigne.single.id, '1');
      expect(horsLigne.single.codeQR, codeSecret);
      expect(signaux, [false, true]);

      gql.reseauCoupe = false;
      await repo.mesBillets();
      expect(signaux, [false, true, false], reason: 'la reconnexion est signalee');
    });

    test('les reservations suivent la meme regle', () async {
      final gql = FauxGql(billetId: '1');
      final signaux = <bool>[];
      final repo = ReservationRepositoryImpl(gql, CacheService(), utilisateurId: '7', onHorsConnexion: signaux.add);
      await repo.mesReservations();
      gql.reseauCoupe = true;
      expect((await repo.mesReservations()).single.billets.single.id, '1');
      expect(signaux, [false, true]);
    });

    test('un autre compte sur le meme appareil ne voit jamais les billets du premier', () async {
      final cache = CacheService();
      final gql = FauxGql(billetId: '1');
      await ReservationRepositoryImpl(gql, cache, utilisateurId: '7').mesBillets();
      await ReservationRepositoryImpl(gql, cache, utilisateurId: '7').mesReservations();

      gql.reseauCoupe = true;
      final autre = ReservationRepositoryImpl(gql, cache, utilisateurId: '8');
      await expectLater(autre.mesBillets(), throwsA(isA<AppException>()));
      await expectLater(autre.mesReservations(), throwsA(isA<AppException>()));

      // et les cles sont bien propres a chaque compte
      expect(cache.lire('mesBillets:7'), isNotNull);
      expect(cache.lire('mesBillets:8'), isNull);
      expect(cache.lire('mesBillets'), isNull);
    });

    test('sans cache et sans reseau, l\'erreur est remontee (pas de donnees inventees)', () async {
      final gql = FauxGql(billetId: '1')..reseauCoupe = true;
      final repo = ReservationRepositoryImpl(gql, CacheService(), utilisateurId: '7');
      await expectLater(
        repo.mesBillets(),
        throwsA(isA<AppException>().having((e) => e.type, 'type', ErreurType.reseau)),
      );
    });
  });

  group('Affichage hors connexion', () {
    Widget liste({required bool hors, required void Function() surLecture}) => ProviderScope(
          overrides: [
            authProvider.overrideWith(FauxAuthParticipant.new),
            billetsHorsConnexionProvider.overrideWith((ref) => hors),
            mesReservationsProvider.overrideWith((ref) async {
              surLecture();
              return [
                Reservation(
                  id: '5', evenement: evenement(), nombrePlaces: 1, statut: 'CONFIRMEE',
                  dateReservation: DateTime(2026, 12, 1), billets: [billet()],
                ),
              ];
            }),
            mesBilletsProvider.overrideWith((ref) async => [billet()]),
          ],
          child: const MaterialApp(home: MesBilletsScreen()),
        );

    testWidgets('bandeau visible hors connexion, puis resynchronisation automatique', (tester) async {
      var lectures = 0;
      await tester.pumpWidget(liste(hors: true, surLecture: () => lectures++));
      await tester.pumpAndSettle();

      expect(find.textContaining('Hors connexion'), findsOneWidget);
      expect(lectures, 1);

      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(lectures, 2, reason: 'une nouvelle tentative toutes les 15 s tant que le reseau manque');

      // retour du reseau : le bandeau disparait et les tentatives s'arretent
      final conteneur = ProviderScope.containerOf(tester.element(find.byType(MesBilletsScreen)));
      conteneur.read(billetsHorsConnexionProvider.notifier).state = false;
      await tester.pumpAndSettle();
      expect(find.textContaining('Hors connexion'), findsNothing);

      final avant = lectures;
      await tester.pump(const Duration(seconds: 60));
      expect(lectures, avant);
    });

    testWidgets('pas de bandeau ni de tentative quand le reseau fonctionne', (tester) async {
      var lectures = 0;
      await tester.pumpWidget(liste(hors: false, surLecture: () => lectures++));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 60));

      expect(find.textContaining('Hors connexion'), findsNothing);
      expect(lectures, 1);
    });

    testWidgets('le detail du billet rappelle que le controle se fait en ligne', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          billetsHorsConnexionProvider.overrideWith((ref) => true),
          mesBilletsProvider.overrideWith((ref) async => [billet()]),
          mesReservationsProvider.overrideWith((ref) async => <Reservation>[]),
        ],
        child: const MaterialApp(home: BilletDetailScreen(billetId: '1')),
      ));
      await tester.pumpAndSettle();

      expect(find.textContaining('Hors connexion : billet enregistré'), findsOneWidget);
      expect(find.textContaining('EF1.'), findsNothing);
    });
  });
}
