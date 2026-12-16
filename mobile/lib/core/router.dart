import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_page.dart';
import '../features/auth/presentation/register_page.dart';
import '../features/home/home_page.dart';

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
      GoRoute(path: '/', builder: (_, __) => const HomePage()),
      GoRoute(path: '/connexion', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/inscription', builder: (_, __) => const RegisterPage()),
    ],
  );
});
