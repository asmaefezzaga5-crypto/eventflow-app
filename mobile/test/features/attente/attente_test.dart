import 'package:eventflow_mobile/core/errors.dart';
import 'package:eventflow_mobile/features/attente/domain/entities/attente.dart';
import 'package:eventflow_mobile/features/attente/domain/repositories/attente_repository.dart';
import 'package:eventflow_mobile/features/attente/presentation/providers/attente_providers.dart';
import 'package:eventflow_mobile/features/attente/presentation/screens/liste_attente_organisateur_screen.dart';
import 'package:eventflow_mobile/features/attente/presentation/screens/ma_liste_attente_screen.dart';
import 'package:eventflow_mobile/features/attente/presentation/widgets/bouton_liste_attente.dart';
import 'package:eventflow_mobile/features/auth/domain/utilisateur.dart';
import 'package:eventflow_mobile/features/auth/presentation/auth_controller.dart';
import 'package:eventflow_mobile/features/events/domain/evenement.dart';
import 'package:eventflow_mobile/features/events/presentation/evenement_detail_screen.dart';
import 'package:eventflow_mobile/features/events/presentation/evenements_providers.dart';
import 'package:eventflow_mobile/features/reservations/domain/reservation.dart';
import 'package:eventflow_mobile/features/reservations/presentation/reservations_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Evenement evenement(String id, {int places = 0, String titre = 'Conférence Flutter'}) => Evenement(
      id: id,
      titre: titre,
      dateDebut: DateTime(2030, 1, 10, 18),
      dateFin: DateTime(2030, 1, 10, 21),
      capacite: 50,
      placesDisponibles: places,
      placesNumerotees: false,
      statut: 'APPROUVE',
      ville: 'Tanger',
    );

DemandeAttenteParticipant demande(
  String id,
  String evenementId,
  String statut, {
  int rang = 0,
  int places = 2,
  DateTime? limite,
  DateTime? cloture,
}) =>
    DemandeAttenteParticipant(
      id: id,
      evenement: evenement(evenementId, titre: 'Événement $evenementId'),
      nombrePlaces: places,
      rang: rang,
      statut: statut,
      dateInscription: DateTime(2026, 12, 20, 9),
      dateLimiteConfirmation: limite,
      dateCloture: cloture,
    );

class FauxAttente implements AttenteRepository {
  FauxAttente({List<DemandeAttenteParticipant>? demandes, SituationAttente? situation})
      : demandes = demandes ?? [],
        situationCourante = situation;

  List<DemandeAttenteParticipant> demandes;
  SituationAttente? situationCourante;
  AppException? erreur;
  final List<({String evenementId, int places})> rejointes = [];
  final List<String> quittees = [];
  final List<String> confirmees = [];
  final List<String> promotions = [];
  int lecturesDemandes = 0;
  int lecturesSituation = 0;

  @override
  Future<List<DemandeAttenteParticipant>> mesDemandes() async {
    lecturesDemandes++;
    return demandes;
  }

  @override
  Future<DemandeAttenteParticipant> rejoindre(String evenementId, int nombrePlaces) async {
    if (erreur != null) throw erreur!;
    rejointes.add((evenementId: evenementId, places: nombrePlaces));
    final d = demande('90', evenementId, attenteEnAttente, rang: 2, places: nombrePlaces);
    demandes = [d, ...demandes];
    return d;
  }

  @override
  Future<void> quitter(String evenementId) async {
    if (erreur != null) throw erreur!;
    quittees.add(evenementId);
  }

  @override
  Future<void> confirmer(String evenementId) async {
    if (erreur != null) throw erreur!;
    confirmees.add(evenementId);
  }

  @override
  Future<SituationAttente> situation(String evenementId) async {
    lecturesSituation++;
    if (erreur != null) throw erreur!;
    return situationCourante!;
  }

  @override
  Future<DemandeOrganisateur> promouvoirSuivant(String evenementId) async {
    if (erreur != null) throw erreur!;
    promotions.add(evenementId);
    return DemandeOrganisateur(
      id: '1',
      participantNom: 'Sara',
      nombrePlaces: 2,
      rang: 0,
      statut: attenteProposee,
      dateInscription: DateTime(2026, 12, 20, 9),
    );
  }
}

class FauxAuthParticipant extends AuthController {
  @override
  AuthState build() => const AuthState.connecte(
        Utilisateur(id: '2', nom: 'Sara', email: 's@e.ma', role: RoleUtilisateur.participant),
        'jeton',
      );
}

DemandeOrganisateur ligne(String id, String nom, int rang, String statut,
        {int places = 1, DateTime? limite, DateTime? cloture}) =>
    DemandeOrganisateur(
      id: id,
      participantNom: nom,
      nombrePlaces: places,
      rang: rang,
      statut: statut,
      dateInscription: DateTime(2026, 12, 20, 9),
      dateLimiteConfirmation: limite,
      dateCloture: cloture,
    );

SituationAttente situation({List<DemandeOrganisateur>? demandes, int enAttente = 4}) => SituationAttente(
      placesDisponibles: 3,
      placesRetenues: 2,
      nbEnAttente: enAttente,
      nbPropositions: 1,
      delaiConfirmationMinutes: 60,
      demandes: demandes ??
          [
            ligne('1', 'Sara', 1, attenteEnAttente),
            ligne('2', 'Omar', 0, attenteProposee, places: 2, limite: DateTime(2030, 1, 1, 12)),
            ligne('3', 'Lina', 0, attenteExpiree, cloture: DateTime(2026, 12, 20, 10)),
          ],
    );

Finder valeurDans(String cle, String valeur) =>
    find.descendant(of: find.byKey(Key(cle)), matching: find.text(valeur));

Widget appli(FauxAttente repo, Widget home, {List<Override> plus = const []}) => ProviderScope(
      overrides: [
        attenteRepositoryProvider.overrideWithValue(repo),
        mesDemandesAttenteProvider.overrideWith((ref) async => repo.mesDemandes()),
        ...plus,
      ],
      child: MaterialApp(home: home),
    );

void main() {
  setUpAll(() async => initializeDateFormatting('fr'));

  group('Lecture des donnees', () {
    test('demande du participant avec son evenement', () {
      final d = DemandeAttenteParticipant.fromJson({
        'id': '5', 'nombrePlaces': 2, 'rang': 3, 'statut': 'EN_ATTENTE',
        'dateInscription': '2026-12-20T09:00:00', 'dateProposition': null,
        'dateLimiteConfirmation': null, 'dateCloture': null,
        'evenement': {
          'id': '10', 'titre': 'Conf', 'description': null, 'dateDebut': '2030-01-10T18:00:00',
          'dateFin': '2030-01-10T21:00:00', 'adresse': null, 'ville': null, 'latitude': null, 'longitude': null,
          'capacite': 50, 'placesDisponibles': 0, 'image': null, 'placesNumerotees': false,
          'statut': 'APPROUVE', 'categorie': null, 'organisateur': {'id': '1', 'nom': 'Orga'},
        },
      });
      expect(d.estEnAttente, isTrue);
      expect(d.estActive, isTrue);
      expect(d.rang, 3);
      expect(d.evenement.id, '10');
      expect(d.dateLimiteConfirmation, isNull);
    });

    test('situation vue par l\'organisateur', () {
      final s = SituationAttente.fromJson({
        'placesDisponibles': 3, 'placesRetenues': 2, 'nbEnAttente': 4, 'nbPropositions': 1,
        'delaiConfirmationMinutes': 60,
        'demandes': [
          {
            'id': '1', 'participantNom': 'Sara', 'nombrePlaces': 2, 'rang': 1, 'statut': 'PROPOSEE',
            'dateInscription': '2026-12-20T09:00:00', 'dateProposition': '2026-12-20T10:00:00',
            'dateLimiteConfirmation': '2026-12-20T11:00:00', 'dateCloture': null,
          },
        ],
      });
      expect(s.placesRetenues, 2);
      expect(s.demandes.single.statut, attenteProposee);
      expect(s.demandes.single.dateLimiteConfirmation, DateTime(2026, 12, 20, 11));
    });

    test('statuts actifs et temps restant', () {
      expect(statutAttenteActif(attenteEnAttente), isTrue);
      expect(statutAttenteActif(attenteProposee), isTrue);
      for (final s in [attenteConfirmee, attenteExpiree, attenteAnnulee]) {
        expect(statutAttenteActif(s), isFalse);
      }
      expect(formatTempsRestant(const Duration(minutes: 42)), '42 min');
      expect(formatTempsRestant(const Duration(hours: 1, minutes: 5)), '1 h 05');
      expect(formatTempsRestant(const Duration(seconds: 20)), 'moins d\'une minute');
      expect(formatTempsRestant(const Duration(minutes: -3)), 'expiré');
    });
  });

  group('Rejoindre la liste d\'attente', () {
    testWidgets('choix du nombre de places puis inscription', (tester) async {
      final repo = FauxAttente();
      await tester.pumpWidget(appli(repo, Scaffold(body: BoutonListeAttente(evenement: evenement('10')))));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rejoindre-attente')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('plus-places')));
      await tester.tap(find.byKey(const Key('plus-places')));
      await tester.pump();
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.byKey(const Key('valider-attente')));
      await tester.pumpAndSettle();

      expect(repo.rejointes.single, (evenementId: '10', places: 3));
      expect(find.text('Vous êtes en position 2 sur la liste d\'attente.'), findsOneWidget);
      // le bouton suit maintenant la demande : plus de seconde inscription possible
      expect(find.byKey(const Key('rejoindre-attente')), findsNothing);
      expect(find.text('Sur la liste d\'attente · position 2'), findsOneWidget);
    });

    testWidgets('une erreur du serveur reste affichee dans la feuille', (tester) async {
      final repo = FauxAttente()
        ..erreur = const AppException('Des places sont disponibles : reservez directement', ErreurType.invalide);
      await tester.pumpWidget(appli(repo, Scaffold(body: BoutonListeAttente(evenement: evenement('10')))));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rejoindre-attente')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('valider-attente')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('erreur-attente')), findsOneWidget);
      expect(find.text('Des places sont disponibles : reservez directement'), findsOneWidget);
      expect(repo.rejointes, isEmpty);
    });

    testWidgets('le nombre de places reste entre 1 et 10', (tester) async {
      await tester.pumpWidget(appli(FauxAttente(), Scaffold(body: BoutonListeAttente(evenement: evenement('10')))));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rejoindre-attente')));
      await tester.pumpAndSettle();

      expect(tester.widget<IconButton>(find.byKey(const Key('moins-places'))).onPressed, isNull);
      for (var i = 0; i < 12; i++) {
        await tester.tap(find.byKey(const Key('plus-places')), warnIfMissed: false);
        await tester.pump();
      }
      expect(find.text('10'), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const Key('plus-places'))).onPressed, isNull);
    });

    testWidgets('deja sur la liste : le bouton affiche la position, ou la place proposee', (tester) async {
      final repo = FauxAttente(demandes: [demande('1', '10', attenteEnAttente, rang: 3)]);
      await tester.pumpWidget(appli(repo, Scaffold(body: BoutonListeAttente(evenement: evenement('10')))));
      await tester.pumpAndSettle();
      expect(find.text('Sur la liste d\'attente · position 3'), findsOneWidget);
      expect(find.byKey(const Key('rejoindre-attente')), findsNothing);

      repo.demandes = [demande('1', '10', attenteProposee, limite: DateTime(2030, 1, 1))];
      final conteneur = ProviderScope.containerOf(tester.element(find.byType(BoutonListeAttente)));
      conteneur.invalidate(mesDemandesAttenteProvider);
      await tester.pumpAndSettle();
      expect(find.text('Une place vous est proposée : confirmer'), findsOneWidget);
    });

    testWidgets('la fiche d\'un evenement complet propose la liste d\'attente (plus de message « bientot »)', (tester) async {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          authProvider.overrideWith(FauxAuthParticipant.new),
          attenteRepositoryProvider.overrideWithValue(FauxAttente()),
          mesDemandesAttenteProvider.overrideWith((ref) async => <DemandeAttenteParticipant>[]),
          evenementDetailProvider.overrideWith((ref, id) async => evenement(id)),
          mesReservationsProvider.overrideWith((ref) async => <Reservation>[]),
        ],
        child: const MaterialApp(home: EvenementDetailScreen(id: '10')),
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('rejoindre-attente')), findsOneWidget);
      expect(find.text('Rejoindre la liste d\'attente'), findsOneWidget);
      expect(find.text('Bientôt disponible'), findsNothing);
    });
  });

  group('Ma liste d\'attente', () {
    List<DemandeAttenteParticipant> exemples() => [
          demande('1', '10', attenteProposee, limite: DateTime.now().add(const Duration(minutes: 30))),
          demande('2', '11', attenteEnAttente, rang: 2),
          demande('3', '12', attenteExpiree, cloture: DateTime(2026, 12, 19)),
          demande('4', '13', attenteConfirmee),
          demande('5', '14', attenteAnnulee),
        ];

    testWidgets('affiche le statut, la position et l\'historique', (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(appli(FauxAttente(demandes: exemples()), const MaListeAttenteView()));
      await tester.pumpAndSettle();

      expect(find.text('Place proposée'), findsOneWidget);
      expect(find.textContaining('Confirmez avant'), findsOneWidget);
      expect(find.text('Position 2 dans la file'), findsOneWidget);
      expect(find.text('Historique'), findsOneWidget);
      expect(find.text('Expirée'), findsOneWidget);
      expect(find.text('Confirmée'), findsOneWidget);
      expect(find.text('Annulée'), findsWidgets);
      expect(find.text('Demande annulée.'), findsOneWidget);
      // les demandes closes n'ont plus d'action
      expect(find.byKey(const Key('quitter-3')), findsNothing);
    });

    testWidgets('confirmer la place proposee', (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(demandes: exemples());
      await tester.pumpWidget(appli(repo, const MaListeAttenteView()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirmer-1')));
      await tester.pumpAndSettle();

      expect(repo.confirmees, ['10']);
      expect(find.text('Réservation confirmée pour « Événement 10 ».'), findsOneWidget);
    });

    testWidgets('refuser la place proposee demande confirmation', (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(demandes: exemples());
      await tester.pumpWidget(appli(repo, const MaListeAttenteView()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('refuser-1')));
      await tester.pumpAndSettle();
      expect(find.text('Refuser la place ?'), findsOneWidget);
      expect(repo.quittees, isEmpty);

      await tester.tap(find.byKey(const Key('confirmer-quitter')));
      await tester.pumpAndSettle();
      expect(repo.quittees, ['10']);
      expect(find.text('Place refusée.'), findsOneWidget);
    });

    testWidgets('quitter la liste : annulation possible, puis confirmation', (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(demandes: exemples());
      await tester.pumpWidget(appli(repo, const MaListeAttenteView()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('quitter-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conserver'));
      await tester.pumpAndSettle();
      expect(repo.quittees, isEmpty);

      await tester.tap(find.byKey(const Key('quitter-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmer-quitter')));
      await tester.pumpAndSettle();
      expect(repo.quittees, ['11']);
      expect(find.text('Vous avez quitté la liste d\'attente.'), findsOneWidget);
    });

    testWidgets('delai depasse : le message du serveur est affiche', (tester) async {
      tester.view.physicalSize = const Size(800, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(demandes: exemples())
        ..erreur = const AppException('Le delai de confirmation est depasse', ErreurType.invalide);
      await tester.pumpWidget(appli(repo, const MaListeAttenteView()));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirmer-1')));
      await tester.pumpAndSettle();

      expect(find.text('Le delai de confirmation est depasse'), findsOneWidget);
      expect(repo.confirmees, isEmpty);
    });

    testWidgets('aucune demande', (tester) async {
      await tester.pumpWidget(appli(FauxAttente(), const MaListeAttenteView()));
      await tester.pumpAndSettle();
      expect(find.textContaining('aucune liste d\'attente'), findsOneWidget);
    });

    testWidgets('se rafraichit automatiquement', (tester) async {
      final repo = FauxAttente(demandes: exemples());
      await tester.pumpWidget(appli(repo, const MaListeAttenteView(intervalle: Duration(seconds: 30))));
      await tester.pumpAndSettle();
      expect(repo.lecturesDemandes, 1);

      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(repo.lecturesDemandes, 2);
    });
  });

  group('Liste d\'attente cote organisateur', () {
    Widget vue(FauxAttente repo, {Duration intervalle = const Duration(seconds: 15)}) => appli(
          repo,
          ListeAttenteOrganisateurView(evenementId: '10', titreEvenement: 'Conférence Flutter', intervalle: intervalle),
        );

    testWidgets('affiche les places, les demandes dans l\'ordre et l\'historique', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(vue(FauxAttente(situation: situation())));
      await tester.pumpAndSettle();

      expect(valeurDans('carte-libres', '3'), findsOneWidget);
      expect(valeurDans('carte-retenues', '2'), findsOneWidget);
      expect(valeurDans('carte-en-attente', '4'), findsOneWidget);
      expect(valeurDans('carte-propositions', '1'), findsOneWidget);
      expect(find.textContaining('délai de confirmation : 60 min'), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('Omar'), findsOneWidget);
      expect(find.textContaining('À confirmer avant'), findsOneWidget);
      expect(find.text('Demandes ouvertes (2)'), findsOneWidget);
      expect(find.text('Historique (1)'), findsOneWidget);
      expect(find.text('Lina'), findsOneWidget);
    });

    testWidgets('proposer la place au prochain participant', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(situation: situation());
      await tester.pumpWidget(vue(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('proposer-suivant')));
      await tester.pumpAndSettle();

      expect(repo.promotions, ['10']);
      expect(find.text('Place proposée à Sara.'), findsOneWidget);
    });

    testWidgets('personne en attente : le bouton est desactive', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(situation: situation(demandes: [], enAttente: 0));
      await tester.pumpWidget(vue(repo));
      await tester.pumpAndSettle();

      expect(tester.widget<FilledButton>(find.byKey(const Key('proposer-suivant'))).onPressed, isNull);
      expect(find.byKey(const Key('aucune-demande')), findsOneWidget);
    });

    testWidgets('une promotion refusee par le serveur affiche son motif', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(situation: situation());
      await tester.pumpWidget(vue(repo));
      await tester.pumpAndSettle();
      repo.erreur = const AppException(
          'Le prochain participant demande 2 place(s) mais seulement 1 sont disponibles', ErreurType.invalide);
      repo.situationCourante = situation();

      await tester.tap(find.byKey(const Key('proposer-suivant')));
      await tester.pumpAndSettle();

      expect(repo.promotions, isEmpty);
      expect(find.textContaining('seulement 1 sont disponibles'), findsOneWidget);
    });

    testWidgets('se rafraichit automatiquement et garde les donnees si la connexion est perdue', (tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = FauxAttente(situation: situation());
      await tester.pumpWidget(vue(repo));
      await tester.pumpAndSettle();
      expect(repo.lecturesSituation, 1);

      repo.erreur = const AppException('Impossible de joindre le serveur.', ErreurType.reseau);
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();

      expect(repo.lecturesSituation, 2);
      expect(valeurDans('carte-libres', '3'), findsOneWidget);
      expect(find.textContaining('Connexion perdue'), findsOneWidget);
    });
  });
}
