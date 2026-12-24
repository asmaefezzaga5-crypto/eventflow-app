import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../evenements/presentation/evenements_providers.dart';
import '../../evenements/presentation/widgets.dart';
import 'admin_providers.dart';

/// Gestion des catégories d'événements (BF-35).
class AdminCategoriesPage extends ConsumerWidget {
  const AdminCategoriesPage({super.key});

  Future<void> _agir(BuildContext context, WidgetRef ref,
      Future<void> Function() action, String succes) async {
    final messager = ScaffoldMessenger.of(context);
    try {
      await action();
      ref.invalidate(adminCategoriesProvider);
      ref.invalidate(categoriesProvider); // met à jour les puces de l'accueil
      messager.showSnackBar(SnackBar(content: Text(succes)));
    } catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _ajouter(BuildContext context, WidgetRef ref) async {
    final nom = TextEditingController();
    final description = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Nouvelle catégorie'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nom,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nom'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              decoration:
                  const InputDecoration(labelText: 'Description (facultatif)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Créer')),
        ],
      ),
    );
    final nomSaisi = nom.text;
    final descriptionSaisie = description.text;
    nom.dispose();
    description.dispose();
    if (ok != true || !context.mounted) return;
    await _agir(
        context,
        ref,
        () => ref
            .read(adminRepositoryProvider)
            .creerCategorie(nomSaisi, descriptionSaisie),
        'Catégorie créée.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(adminCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Catégories')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _ajouter(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter'),
      ),
      body: liste.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErreurAvecRetry(
            message: e.toString(),
            onRetry: () => ref.invalidate(adminCategoriesProvider)),
        data: (l) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
          itemCount: l.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final c = l[i];
            final description = c['description'] as String?;
            return Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                leading: const Icon(Icons.category_outlined),
                title: Text(c['nom'] as String,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: description == null || description.isEmpty
                    ? null
                    : Text(description),
                trailing: IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _agir(
                      context,
                      ref,
                      () => ref
                          .read(adminRepositoryProvider)
                          .supprimerCategorie(c['id'].toString()),
                      'Catégorie supprimée.'),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
