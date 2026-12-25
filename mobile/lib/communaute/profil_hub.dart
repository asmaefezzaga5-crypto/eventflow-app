import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'features/evenements/presentation/widgets.dart';
import 'features/profil/presentation/profil_page.dart';
import 'features/reseau/presentation/reseau_providers.dart';

/// Onglet « Profil » : profil détaillé (Ilham) + raccourcis vers les fonctions de la binôme.
class ProfilHub extends ConsumerWidget {
  const ProfilHub({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    final participant = role == RoleUtilisateur.participant;
    final admin = role == RoleUtilisateur.administrateur;
    final profil = ref.watch(profilProvider);
    final demandes =
        participant ? (ref.watch(demandesRecuesProvider).valueOrNull?.length ?? 0) : 0;

    Widget entree(IconData icone, String titre, VoidCallback onTap, {int pastille = 0}) =>
        Card(
          child: ListTile(
            leading: Badge(
              isLabelVisible: pastille > 0,
              label: Text('$pastille'),
              child: Icon(icone),
            ),
            title: Text(titre),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon profil'),
        actions: [
          if (profil.valueOrNull != null)
            IconButton(
              tooltip: 'Modifier le profil',
              icon: const Icon(Icons.edit),
              onPressed: () =>
                  context.push('/profil/modifier', extra: profil.valueOrNull),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          profil.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => ErreurAvecRetry(
              message: e.toString(),
              onRetry: () => ref.invalidate(profilProvider),
            ),
            data: (p) {
              final nom = (p['nom'] as String?) ?? '';
              final ville = p['ville'] as String?;
              final bio = p['bio'] as String?;
              final centres =
                  (p['centresInteret'] as List? ?? const []).cast<String>();
              return Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    child: Text(nom.isEmpty ? '?' : nom[0].toUpperCase(),
                        style: const TextStyle(fontSize: 36)),
                  ),
                  const SizedBox(height: 12),
                  Text(nom, style: Theme.of(context).textTheme.headlineSmall),
                  Text((p['email'] as String?) ?? ''),
                  const SizedBox(height: 8),
                  Chip(label: Text((p['role'] as String?) ?? '')),
                  if (ville != null && ville.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.location_city),
                      title: const Text('Ville'),
                      subtitle: Text(ville),
                    ),
                  if (bio != null && bio.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('Bio'),
                      subtitle: Text(bio),
                    ),
                  if (centres.isNotEmpty)
                    ListTile(
                      leading: const Icon(Icons.interests),
                      title: const Text("Centres d'intérêt"),
                      subtitle: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [for (final c in centres) Chip(label: Text(c))],
                      ),
                    ),
                ],
              );
            },
          ),
          const Divider(height: 32),
          if (participant) ...[
            entree(Icons.favorite_border, 'Mes favoris',
                () => context.push('/decouvrir/favoris')),
            entree(Icons.groups_outlined, 'Réseau et messages',
                () => context.push('/decouvrir/reseau'),
                pastille: demandes),
            entree(Icons.hourglass_bottom_outlined, "Ma liste d'attente",
                () => context.push('/billets/attente')),
            entree(Icons.workspace_premium_outlined, 'Mes certificats',
                () => context.push('/billets/certificats')),
            entree(Icons.notifications_none, 'Mes alertes',
                () => context.go('/notifications')),
          ],
          if (!participant && !admin)
            entree(Icons.summarize_outlined, 'Rapports PDF',
                () => context.push('/rapports')),
          if (admin) ...[
            entree(Icons.summarize_outlined, 'Rapports PDF',
                () => context.push('/rapports')),
            entree(Icons.fact_check_outlined, 'Modération et suppression',
                () => context.push('/decouvrir/moderation')),
          ],
          entree(Icons.verified_outlined, 'Vérifier un certificat',
              () => context.push('/verification')),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _confirmerDeconnexion(context, ref),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmerDeconnexion(BuildContext context, WidgetRef ref) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Les données enregistrées sur cet appareil seront effacées.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(contexte, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(contexte, true),
              child: const Text('Se déconnecter')),
        ],
      ),
    );
    if (confirme == true) {
      await ref.read(authProvider.notifier).deconnecter();
    }
  }
}
