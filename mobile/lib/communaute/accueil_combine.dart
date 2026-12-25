import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/complements.dart';
import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'features/reseau/presentation/reseau_providers.dart';

/// Navigation du bas combinant les deux parties, selon le rôle.
///
/// Branches du routeur : 0 accueil · 1 billets · 2 mes événements · 3 modération ·
/// 4 alertes · 5 profil · 6 carte · 7 réseau · 8 utilisateurs · 9 catégories.
class AccueilCombine extends ConsumerWidget {
  const AccueilCombine({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role ?? RoleUtilisateur.participant;

    final demandes = role == RoleUtilisateur.participant
        ? (ref.watch(demandesRecuesProvider).valueOrNull?.length ?? 0)
        : 0;

    NavigationDestination onglet(IconData icone, IconData pleine, String label,
            {Widget Function(Widget)? decorer}) =>
        NavigationDestination(
          icon: decorer != null ? decorer(Icon(icone)) : Icon(icone),
          selectedIcon: Icon(pleine),
          label: label,
        );

    final List<int> branches;
    final List<NavigationDestination> destinations;

    switch (role) {
      case RoleUtilisateur.participant:
        branches = [0, 6, 1, 7, 5];
        destinations = [
          onglet(Icons.home_outlined, Icons.home, 'Accueil'),
          onglet(Icons.map_outlined, Icons.map, 'Carte'),
          onglet(Icons.confirmation_number_outlined, Icons.confirmation_number, 'Billets'),
          onglet(Icons.groups_outlined, Icons.groups, 'Réseau',
              decorer: (i) => Badge(
                    isLabelVisible: demandes > 0,
                    label: Text('$demandes'),
                    child: i,
                  )),
          onglet(Icons.person_outline, Icons.person, 'Profil'),
        ];
      case RoleUtilisateur.organisateur:
        branches = [0, 2, 4, 5];
        destinations = [
          onglet(Icons.home_outlined, Icons.home, 'Accueil'),
          onglet(Icons.event_note_outlined, Icons.event_note, 'Mes événements'),
          onglet(Icons.notifications_outlined, Icons.notifications, 'Alertes',
              decorer: ref.watch(pastilleNotificationsProvider)),
          onglet(Icons.person_outline, Icons.person, 'Profil'),
        ];
      case RoleUtilisateur.administrateur:
        branches = [0, 8, 3, 9, 5];
        destinations = [
          onglet(Icons.dashboard_outlined, Icons.dashboard, 'Activité'),
          onglet(Icons.people_outline, Icons.people, 'Utilisateurs'),
          onglet(Icons.fact_check_outlined, Icons.fact_check, 'Modération'),
          onglet(Icons.category_outlined, Icons.category, 'Catégories'),
          onglet(Icons.person_outline, Icons.person, 'Profil'),
        ];
    }

    final position = branches.indexOf(shell.currentIndex);
    // Page hors barre (ex. Alertes pour un participant) : aucun onglet n'est faux, on garde le dernier.
    final selectedIndex = position == -1 ? 0 : position;

    return ref.watch(enveloppeAccueilProvider)(Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          final branche = branches[index];
          shell.goBranch(branche, initialLocation: branche == shell.currentIndex);
        },
        destinations: destinations,
      ),
    ));
  }
}
