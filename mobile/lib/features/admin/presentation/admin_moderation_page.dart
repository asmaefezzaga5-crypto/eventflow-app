import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../evenements/domain/evenement.dart';
import '../../evenements/presentation/widgets.dart';
import 'admin_providers.dart';

/// Modération : approuver, masquer ou supprimer les événements en attente (BF-34).
class AdminModerationPage extends ConsumerWidget {
  const AdminModerationPage({super.key});

  Future<void> _agir(BuildContext context, WidgetRef ref,
      Future<void> Function() action, String succes) async {
    final messager = ScaffoldMessenger.of(context);
    try {
      await action();
      ref.invalidate(adminModerationProvider);
      ref.invalidate(adminStatsProvider);
      messager.showSnackBar(SnackBar(content: Text(succes)));
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<bool> _confirmer(BuildContext context, String titre) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(titre),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(adminModerationProvider);
    final depot = ref.read(adminRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Modération')),
      body: liste.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(adminModerationProvider)),
        data: (l) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(adminModerationProvider);
            await ref.read(adminModerationProvider.future);
          },
          child: l.isEmpty
              ? ListView(children: const [
                  SizedBox(height: 120),
                  Icon(Icons.verified_outlined, size: 56),
                  SizedBox(height: 12),
                  Text('Aucun événement à modérer.',
                      textAlign: TextAlign.center),
                ])
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: l.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (_, i) {
                    final e = l[i];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ImageEvenement(
                url: e.image, hauteur: 110, categorie: e.categorie?.nom),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.titre,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16)),
                                const SizedBox(height: 4),
                                Text(
                                    '${formaterDateHeure(e.dateDebut)} · ${e.ville ?? ''}\n'
                                    'Par ${e.organisateurNom ?? '—'}'),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () => _agir(
                                            context,
                                            ref,
                                            () => depot.moderer(e.id, 'APPROUVE'),
                                            'Événement approuvé.'),
                                        child: const Text('Approuver'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _agir(
                                            context,
                                            ref,
                                            () => depot.moderer(e.id, 'MASQUE'),
                                            'Événement masqué.'),
                                        child: const Text('Masquer'),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Supprimer',
                                      onPressed: () async {
                                        if (await _confirmer(
                                            context, 'Supprimer « ${e.titre} » ?')) {
                                          if (!context.mounted) return;
                                          await _agir(
                                              context,
                                              ref,
                                              () => depot.supprimerEvenement(e.id),
                                              'Événement supprimé.');
                                        }
                                      },
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
