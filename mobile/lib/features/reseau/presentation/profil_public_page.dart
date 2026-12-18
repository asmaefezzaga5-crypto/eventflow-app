import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../evenements/presentation/widgets.dart';
import '../domain/reseau.dart';
import 'reseau_page.dart';
import 'reseau_providers.dart';

/// Profil public d'un autre utilisateur (BF-19) avec les actions de connexion (BF-21).
class ProfilPublicPage extends ConsumerWidget {
  const ProfilPublicPage({super.key, required this.id});

  final String id;

  Future<void> _agir(BuildContext context, WidgetRef ref,
      Future<void> Function() action) async {
    final messager = ScaffoldMessenger.of(context);
    try {
      await action();
      ref.invalidate(profilPublicProvider(id));
      ref.invalidate(demandesRecuesProvider);
      ref.invalidate(mesConnexionsProvider);
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profil = ref.watch(profilPublicProvider(id));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: profil.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(profilPublicProvider(id))),
        data: (p) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: Marque.degrade,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Column(
                children: [
                  AvatarPersonne(p.nom, rayon: 40),
                  const SizedBox(height: 12),
                  Text(p.nom,
                      style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                  if (p.ville != null && p.ville!.isNotEmpty)
                    Text(p.ville!,
                        style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (p.bio != null && p.bio!.isNotEmpty) ...[
              Text('À propos',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(p.bio!),
              const SizedBox(height: 16),
            ],
            if (p.centresInteret.isNotEmpty) ...[
              Text("Centres d'intérêt",
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in p.centresInteret) Chip(label: Text(c)),
                ],
              ),
              const SizedBox(height: 16),
            ],
            const SizedBox(height: 8),
            _Action(
              profil: p,
              onDemander: () => _agir(context, ref,
                  () => ref.read(reseauRepositoryProvider).envoyerDemande(p.id)),
              onAccepter: () => _agir(context, ref,
                  () => ref.read(reseauRepositoryProvider).accepter(p.connexionId!)),
              onRefuser: () => _agir(context, ref,
                  () => ref.read(reseauRepositoryProvider).refuser(p.connexionId!)),
              onMessage: () => context
                  .push('/chat/${p.connexionId}?nom=${Uri.encodeQueryComponent(p.nom)}'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.profil,
    required this.onDemander,
    required this.onAccepter,
    required this.onRefuser,
    required this.onMessage,
  });

  final ProfilPublic profil;
  final VoidCallback onDemander;
  final VoidCallback onAccepter;
  final VoidCallback onRefuser;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    switch (profil.etat) {
      case EtatConnexion.aucune:
        return FilledButton.icon(
          onPressed: onDemander,
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Se connecter'),
        );
      case EtatConnexion.demandeEnvoyee:
        return FilledButton.icon(
          onPressed: null,
          icon: const Icon(Icons.hourglass_top_rounded),
          label: const Text('Demande envoyée'),
        );
      case EtatConnexion.demandeRecue:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                  onPressed: onRefuser, child: const Text('Refuser')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                  onPressed: onAccepter, child: const Text('Accepter')),
            ),
          ],
        );
      case EtatConnexion.connectes:
        return FilledButton.icon(
          onPressed: onMessage,
          icon: const Icon(Icons.chat_bubble_outline_rounded),
          label: const Text('Envoyer un message'),
        );
    }
  }
}
