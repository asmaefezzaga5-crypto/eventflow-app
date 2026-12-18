import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/evenements/presentation/evenement_detail_page.dart';
import '../features/home/shell_page.dart';
import '../features/notifications/presentation/notifications_page.dart';
import '../features/profil/presentation/profil_modifier_page.dart';
import '../features/reseau/presentation/chat_page.dart';
import '../features/reseau/presentation/participants_page.dart';
import '../features/reseau/presentation/profil_public_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Fait réévaluer les redirections quand l'état de connexion change.
  final rafraichir = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, __) => rafraichir.value++);
  ref.onDispose(rafraichir.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: rafraichir,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final lieu = state.matchedLocation;

      if (auth.isLoading) return lieu == '/splash' ? null : '/splash';

      final connecte = auth.value != null;
      final surPageAuth = lieu == '/connexion' || lieu == '/inscription';

      if (lieu == '/splash') return connecte ? '/' : '/connexion';
      if (!connecte && !surPageAuth) return '/connexion';
      if (connecte && surPageAuth) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
      GoRoute(path: '/', builder: (_, __) => const ShellPage()),
      GoRoute(
        path: '/evenement/:id',
        builder: (_, state) =>
            EvenementDetailPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/profil/modifier',
        builder: (_, state) => ProfilModifierPage(
            profil: state.extra as Map<String, dynamic>),
      ),
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsPage()),
      GoRoute(
        path: '/evenement/:id/participants',
        builder: (_, state) =>
            ParticipantsPage(evenementId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/profil-public/:id',
        builder: (_, state) => ProfilPublicPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (_, state) => ChatPage(
          connexionId: state.pathParameters['id']!,
          nom: state.uri.queryParameters['nom'] ?? 'Conversation',
        ),
      ),
      GoRoute(
        path: '/connexion',
        builder: (_, state) => LoginPage(
          email: state.uri.queryParameters['email'],
          inscrit: state.uri.queryParameters['inscrit'] == '1',
        ),
      ),
      GoRoute(path: '/inscription', builder: (_, __) => const RegisterPage()),
    ],
  );
});
