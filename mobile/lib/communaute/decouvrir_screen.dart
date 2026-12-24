import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'features/reseau/presentation/reseau_providers.dart';

/// Point d'entree des fonctionnalites de decouverte, de reseau et d'administration.
class DecouvrirScreen extends ConsumerWidget {
  const DecouvrirScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    final admin = role == RoleUtilisateur.administrateur;
    final participant = role == RoleUtilisateur.participant;

    final demandes =
        participant ? (ref.watch(demandesRecuesProvider).valueOrNull?.length ?? 0) : 0;

    Widget entree(IconData icone, String titre, String chemin, {int pastille = 0}) => Card(
          child: ListTile(
            leading: Badge(
              isLabelVisible: pastille > 0,
              label: Text('$pastille'),
              child: Icon(icone),
            ),
            title: Text(titre),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/decouvrir/$chemin'),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Découvrir')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!admin) entree(Icons.search, 'Recherche et recommandations', 'explorer'),
          if (participant) ...[
            entree(Icons.map_outlined, 'Carte', 'carte'),
            entree(Icons.favorite_border, 'Mes favoris', 'favoris'),
            entree(Icons.groups_outlined, 'Réseau et messages', 'reseau', pastille: demandes),
          ],
          if (admin) ...[
            entree(Icons.dashboard_outlined, 'Activité de la plateforme', 'activite'),
            entree(Icons.people_outline, 'Utilisateurs', 'utilisateurs'),
            entree(Icons.fact_check_outlined, 'Modération et suppression', 'moderation'),
            entree(Icons.category_outlined, 'Catégories', 'categories'),
          ],
          entree(Icons.badge_outlined, 'Mon profil détaillé', 'profil'),
        ],
      ),
    );
  }
}
