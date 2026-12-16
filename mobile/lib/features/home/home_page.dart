import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/presentation/auth_controller.dart';

/// Page d'accueil provisoire : sera remplacée par la liste des événements.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final utilisateur = ref.watch(authControllerProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('EventFlow'),
        actions: [
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(authControllerProvider.notifier).deconnecter(),
          ),
        ],
      ),
      body: Center(
        child: Text(
          'Bonjour ${utilisateur?.nom ?? ''} (${utilisateur?.role.name ?? ''})',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
    );
  }
}
