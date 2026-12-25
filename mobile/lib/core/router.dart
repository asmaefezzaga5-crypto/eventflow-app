import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../communaute/accueil_combine.dart';
import '../communaute/accueil_page.dart';
import '../communaute/decouvrir_screen.dart';
import '../communaute/features/auth/presentation/login_page.dart';
import '../communaute/features/auth/presentation/register_page.dart';
import '../communaute/features/evenements/presentation/evenement_detail_page.dart';
import '../communaute/profil_hub.dart';
import '../communaute/features/home/home_page.dart';
import '../communaute/features/carte/presentation/carte_page.dart';
import '../communaute/features/favoris/presentation/favoris_page.dart';
import '../communaute/features/reseau/presentation/reseau_page.dart';
import '../communaute/features/profil/presentation/profil_page.dart';
import '../communaute/features/admin/presentation/admin_dashboard_page.dart';
import '../communaute/features/admin/presentation/admin_utilisateurs_page.dart';
import '../communaute/features/admin/presentation/admin_moderation_page.dart';
import '../communaute/features/admin/presentation/admin_categories_page.dart';
import '../communaute/features/notifications/presentation/notifications_page.dart';
import '../communaute/features/profil/presentation/profil_modifier_page.dart';
import '../communaute/features/reseau/presentation/chat_page.dart';
import '../communaute/features/reseau/presentation/participants_page.dart';
import '../communaute/features/reseau/presentation/profil_public_page.dart';
import '../features/attente/presentation/screens/liste_attente_organisateur_screen.dart';
import '../features/attente/presentation/screens/ma_liste_attente_screen.dart';
import '../features/auth/domain/utilisateur.dart';
import '../features/certificats/presentation/screens/certificat_detail_screen.dart';
import '../features/certificats/presentation/screens/mes_certificats_screen.dart';
import '../features/certificats/presentation/screens/verification_screen.dart';
import '../features/rapports/presentation/screens/rapports_screen.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/chargement_screen.dart';
import '../features/events/presentation/creer_evenement_screen.dart';
import '../features/events/domain/evenement.dart';
import '../features/events/presentation/mes_evenements_screen.dart';
import '../features/events/presentation/moderation_evenements_screen.dart';
import '../features/reservations/presentation/mes_billets_screen.dart';
import '../features/events/presentation/screens/modifier_evenement_screen.dart';
import '../features/tickets/presentation/screens/billet_detail_screen.dart';
import '../features/scanner/presentation/screens/scanner_screen.dart';
import '../features/suivi/presentation/screens/participants_screen.dart';
import '../features/suivi/presentation/screens/tableau_de_bord_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final etatAuth = ValueNotifier<AuthState>(ref.read(authProvider));
  ref.listen<AuthState>(authProvider, (_, suivant) => etatAuth.value = suivant);
  ref.onDispose(etatAuth.dispose);

  return GoRouter(
    initialLocation: '/evenements',
    refreshListenable: etatAuth,
    redirect: (context, state) {
      final etat = etatAuth.value;
      final lieu = state.matchedLocation;
      final surEcranAuth = lieu == '/connexion' || lieu == '/inscription';

      if (etat.status == AuthStatus.initial) {
        return lieu == '/chargement' ? null : '/chargement';
      }
      if (etat.status == AuthStatus.deconnecte) {
        return surEcranAuth ? null : '/connexion';
      }
      if (surEcranAuth || lieu == '/chargement') {
        return '/evenements';
      }
      final role = etat.utilisateur?.role;
      if ((lieu == '/evenements/creer' || lieu == '/mes-evenements') &&
          role != RoleUtilisateur.organisateur) {
        return '/evenements';
      }
      if (lieu == '/moderation' && role != RoleUtilisateur.administrateur) {
        return '/evenements';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/chargement', builder: (context, state) => const ChargementScreen()),
      GoRoute(
        path: '/connexion',
        builder: (context, state) => LoginPage(
          email: state.uri.queryParameters['email'],
          inscrit: state.uri.queryParameters['inscrit'] == '1',
        ),
      ),
      GoRoute(path: '/inscription', builder: (context, state) => const RegisterPage()),
      // Fonctionnalites de decouverte, reseau et administration.
      GoRoute(path: '/decouvrir', builder: (context, state) => const DecouvrirScreen()),
      GoRoute(
        path: '/decouvrir/explorer',
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: '/decouvrir/carte',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.participant ? null : '/decouvrir',
        builder: (context, state) => const CartePage(),
      ),
      GoRoute(
        path: '/decouvrir/favoris',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.participant ? null : '/decouvrir',
        builder: (context, state) => const FavorisPage(),
      ),
      GoRoute(
        path: '/decouvrir/reseau',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.participant ? null : '/decouvrir',
        builder: (context, state) => const ReseauPage(),
      ),
      GoRoute(
        path: '/decouvrir/profil',
        builder: (context, state) => const ProfilPage(),
      ),
      GoRoute(
        path: '/decouvrir/activite',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/decouvrir',
        builder: (context, state) => const AdminDashboardPage(),
      ),
      GoRoute(
        path: '/decouvrir/utilisateurs',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/decouvrir',
        builder: (context, state) => const AdminUtilisateursPage(),
      ),
      GoRoute(
        path: '/decouvrir/moderation',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/decouvrir',
        builder: (context, state) => const AdminModerationPage(),
      ),
      GoRoute(
        path: '/decouvrir/categories',
        redirect: (context, state) =>
            ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/decouvrir',
        builder: (context, state) => const AdminCategoriesPage(),
      ),
      GoRoute(
        path: '/evenement/:id',
        builder: (context, state) => EvenementDetailPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/evenement/:id/participants',
        builder: (context, state) => ParticipantsPage(evenementId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/profil-public/:id',
        builder: (context, state) => ProfilPublicPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) => ChatPage(
          connexionId: state.pathParameters['id']!,
          nom: state.uri.queryParameters['nom'] ?? 'Conversation',
        ),
      ),
      GoRoute(
        path: '/profil/modifier',
        builder: (context, state) =>
            ProfilModifierPage(profil: state.extra as Map<String, dynamic>),
      ),
      GoRoute(path: '/verification', builder: (context, state) => const VerificationScreen()),
      GoRoute(
        path: '/rapports',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role == RoleUtilisateur.participant) return '/evenements';
          return null;
        },
        builder: (context, state) => const RapportsScreen(),
      ),
      // Plein ecran : modification d'un evenement (proprietaire uniquement, verifie aussi par le serveur).
      GoRoute(
        path: '/evenements/:id/modifier',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role != RoleUtilisateur.organisateur) return '/evenements';
          return null;
        },
        builder: (context, state) => ModifierEvenementScreen(
          id: state.pathParameters['id']!,
          evenement: state.extra is Evenement ? state.extra as Evenement : null,
        ),
      ),
      // Plein ecran : suivi d'un evenement par son organisateur (le serveur verifie aussi la propriete).
      GoRoute(
        path: '/evenements/:id/tableau-de-bord',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role != RoleUtilisateur.organisateur) return '/evenements';
          return null;
        },
        builder: (context, state) => TableauDeBordScreen(
          evenementId: state.pathParameters['id']!,
          titreEvenement: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: '/evenements/:id/liste-attente',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role != RoleUtilisateur.organisateur) return '/evenements';
          return null;
        },
        builder: (context, state) => ListeAttenteOrganisateurScreen(
          evenementId: state.pathParameters['id']!,
          titreEvenement: state.extra is String ? state.extra as String : null,
        ),
      ),
      GoRoute(
        path: '/evenements/:id/participants',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role != RoleUtilisateur.organisateur) return '/evenements';
          return null;
        },
        builder: (context, state) => ParticipantsScreen(
          evenementId: state.pathParameters['id']!,
          titreEvenement: state.extra is String ? state.extra as String : null,
        ),
      ),
      // Plein ecran, hors de la barre de navigation : scanner d'un evenement de l'organisateur.
      GoRoute(
        path: '/scanner/:evenementId',
        redirect: (context, state) {
          final role = ref.read(authProvider).utilisateur?.role;
          if (role != RoleUtilisateur.organisateur) return '/evenements';
          return null;
        },
        builder: (context, state) => ScannerScreen(
          evenementId: state.pathParameters['evenementId']!,
          titreEvenement: state.extra is String ? state.extra as String : null,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AccueilCombine(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/evenements',
              builder: (context, state) => const AccueilPage(),
              routes: [
                GoRoute(
                  path: 'creer',
                  redirect: (context, state) {
                    final role = ref.read(authProvider).utilisateur?.role;
                    if (role != RoleUtilisateur.organisateur) return '/evenements';
                    return null;
                  },
                  builder: (context, state) => const CreerEvenementScreen(),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      EvenementDetailPage(id: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/billets',
              builder: (context, state) => const MesBilletsScreen(),
              routes: [
                GoRoute(
                  path: 'attente',
                  builder: (context, state) => const MaListeAttenteScreen(),
                ),
                // Avant ':billetId', sinon « certificats » serait lu comme un identifiant de billet.
                GoRoute(
                  path: 'certificats',
                  redirect: (context, state) {
                    final role = ref.read(authProvider).utilisateur?.role;
                    if (role != RoleUtilisateur.participant) return '/evenements';
                    return null;
                  },
                  builder: (context, state) => const MesCertificatsScreen(),
                  routes: [
                    GoRoute(
                      path: ':numero',
                      builder: (context, state) =>
                          CertificatDetailScreen(numero: state.pathParameters['numero']!),
                    ),
                  ],
                ),
                GoRoute(
                  path: ':billetId',
                  builder: (context, state) =>
                      BilletDetailScreen(billetId: state.pathParameters['billetId']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/mes-evenements',
              redirect: (context, state) {
                final role = ref.read(authProvider).utilisateur?.role;
                if (role != RoleUtilisateur.organisateur) return '/evenements';
                return null;
              },
              builder: (context, state) => const MesEvenementsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/moderation',
              redirect: (context, state) {
                final role = ref.read(authProvider).utilisateur?.role;
                if (role != RoleUtilisateur.administrateur) return '/evenements';
                return null;
              },
              builder: (context, state) => const ModerationEvenementsScreen(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/notifications',
              builder: (context, state) => const NotificationsPage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profil', builder: (context, state) => const ProfilHub()),
          ]),
          // Branches 6 a 9 : onglets propres a chaque role (voir AccueilCombine).
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/carte',
              redirect: (context, state) =>
                  ref.read(authProvider).utilisateur?.role == RoleUtilisateur.participant ? null : '/evenements',
              builder: (context, state) => const CartePage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/reseau',
              redirect: (context, state) =>
                  ref.read(authProvider).utilisateur?.role == RoleUtilisateur.participant ? null : '/evenements',
              builder: (context, state) => const ReseauPage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/utilisateurs',
              redirect: (context, state) =>
                  ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/evenements',
              builder: (context, state) => const AdminUtilisateursPage(),
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/categories',
              redirect: (context, state) =>
                  ref.read(authProvider).utilisateur?.role == RoleUtilisateur.administrateur ? null : '/evenements',
              builder: (context, state) => const AdminCategoriesPage(),
            ),
          ]),
        ],
      ),
    ],
  );
});
