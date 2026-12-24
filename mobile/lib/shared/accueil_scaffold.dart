import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/complements.dart';
import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';

/// Structure de l'application connectee : barre de navigation du bas adaptee au role.
class AccueilScaffold extends ConsumerWidget {
  const AccueilScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role ?? RoleUtilisateur.participant;

    final (int deuxiemeBranche, NavigationDestination deuxiemeOnglet) = switch (role) {
      RoleUtilisateur.organisateur => (
          2,
          const NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Mes événements',
          ),
        ),
      RoleUtilisateur.administrateur => (
          3,
          const NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Modération',
          ),
        ),
      RoleUtilisateur.participant => (
          1,
          const NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number),
            label: 'Mes billets',
          ),
        ),
    };

    final branches = [0, deuxiemeBranche, 4, 5];
    final position = branches.indexOf(shell.currentIndex);
    final selectedIndex = position == -1 ? 0 : position;

    return ref.watch(enveloppeAccueilProvider)(Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          final branche = branches[index];
          shell.goBranch(branche, initialLocation: branche == shell.currentIndex);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.event_outlined),
            selectedIcon: Icon(Icons.event),
            label: 'Événements',
          ),
          deuxiemeOnglet,
          NavigationDestination(
            icon: ref.watch(pastilleNotificationsProvider)(const Icon(Icons.notifications_outlined)),
            selectedIcon: const Icon(Icons.notifications),
            label: 'Notifications',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    ));
  }
}
