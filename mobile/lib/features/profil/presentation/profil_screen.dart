import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';

class ProfilScreen extends ConsumerWidget {
  const ProfilScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final utilisateur = ref.watch(authProvider).utilisateur;
    final couleurs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: utilisateur == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: couleurs.primaryContainer,
                    child: Text(
                      utilisateur.nom.isEmpty ? '?' : utilisateur.nom[0].toUpperCase(),
                      style: TextStyle(fontSize: 36, color: couleurs.onPrimaryContainer),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(child: Text(utilisateur.nom, style: Theme.of(context).textTheme.titleLarge)),
                Center(child: Text(utilisateur.email, style: TextStyle(color: couleurs.onSurfaceVariant))),
                const SizedBox(height: 8),
                Center(child: Chip(label: Text(roleLibelle(utilisateur.role)))),
                const SizedBox(height: 16),
                if (utilisateur.ville != null)
                  ListTile(
                    leading: const Icon(Icons.location_city_outlined),
                    title: const Text('Ville'),
                    subtitle: Text(utilisateur.ville!),
                  ),
                const ListTile(
                  leading: Icon(Icons.dns_outlined),
                  title: Text('Serveur'),
                  subtitle: Text(AppConfig.apiUrl),
                ),
                if (utilisateur.role == RoleUtilisateur.participant)
                  ListTile(
                    leading: const Icon(Icons.workspace_premium_outlined),
                    title: const Text('Mes certificats'),
                    onTap: () => context.go('/billets/certificats'),
                  ),
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('Découvrir'),
                  onTap: () => context.push('/decouvrir'),
                ),
                ListTile(
                  leading: const Icon(Icons.verified_outlined),
                  title: const Text('Vérifier un certificat'),
                  onTap: () => context.push('/verification'),
                ),
                if (utilisateur.role != RoleUtilisateur.participant)
                  ListTile(
                    leading: const Icon(Icons.summarize_outlined),
                    title: const Text('Rapports PDF'),
                    onTap: () => context.push('/rapports'),
                  ),
                const SizedBox(height: 24),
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
          TextButton(onPressed: () => Navigator.pop(contexte, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(contexte, true), child: const Text('Se déconnecter')),
        ],
      ),
    );
    if (confirme == true) {
      await ref.read(authProvider.notifier).deconnecter();
    }
  }
}
