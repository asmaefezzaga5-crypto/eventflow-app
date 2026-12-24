import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../evenements/presentation/evenements_providers.dart';
import '../../evenements/presentation/widgets.dart';

/// Mes événements favoris (BF-10), enregistrés sur le téléphone.
class FavorisPage extends ConsumerWidget {
  const FavorisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favoris = ref.watch(favorisProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Mes favoris')),
      body: favoris.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (liste) => liste.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                      'Aucun favori pour le moment.\nAppuie sur le cœur dans le détail d\'un événement.',
                      textAlign: TextAlign.center),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: liste.length,
                itemBuilder: (_, i) => CarteEvenement(liste[i]),
              ),
      ),
    );
  }
}
