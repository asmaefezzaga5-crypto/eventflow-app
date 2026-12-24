import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../certificats/presentation/providers/certificat_providers.dart';
import '../../domain/entities/rapport.dart';
import '../providers/rapport_providers.dart';
import '../screens/apercu_rapport_screen.dart';

class HistoriqueRapports extends ConsumerWidget {
  const HistoriqueRapports({super.key, this.globauxSeulement = false});

  final bool globauxSeulement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(historiqueRapportsProvider).when(
          loading: () => const LoadingView(),
          error: (erreur, _) => ErrorView(
            message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
            onRetry: () => ref.invalidate(historiqueRapportsProvider),
          ),
          data: (tous) {
            final liste = globauxSeulement
                ? tous.where((r) => r.type == TypeRapport.global).toList()
                : tous;
            return RefreshIndicator(
              onRefresh: () => ref.refresh(historiqueRapportsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: liste.isEmpty
                    ? const [
                        SizedBox(height: 48),
                        EmptyView(
                          icone: Icons.summarize_outlined,
                          message: 'Aucun rapport généré pour le moment.',
                        ),
                      ]
                    : [for (final r in liste) _Carte(rapport: r)],
              ),
            );
          },
        );
  }
}

class _Carte extends ConsumerWidget {
  const _Carte({required this.rapport});

  final Rapport rapport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(pdfRapportProvider(rapport.id));
    final fichier = etat.fichier;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              title: Text(rapport.type.libelle),
              subtitle: Text('${rapport.sujet}\n'
                  'Généré le ${formatDateHeure(rapport.dateGeneration)} par ${rapport.auteurNom}\n'
                  '${rapport.nomFichier}'),
              trailing: IconButton(
                tooltip: 'Supprimer',
                onPressed: () => _supprimer(context, ref),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: etat.enCours
                  ? LinearProgressIndicator(value: etat.progression)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (etat.erreur != null)
                          Text(etat.erreur!,
                              style: TextStyle(color: Theme.of(context).colorScheme.error)),
                        if (fichier == null)
                          FilledButton.icon(
                            onPressed: () => ref
                                .read(pdfRapportProvider(rapport.id).notifier)
                                .telecharger(rapport),
                            icon: const Icon(Icons.download),
                            label: const Text('Télécharger'),
                          )
                        else
                          Wrap(spacing: 8, runSpacing: 8, children: [
                            FilledButton(
                              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => ApercuRapportScreen(
                                    titre: rapport.type.libelle, chemin: fichier.path),
                              )),
                              child: const Text('Prévisualiser'),
                            ),
                            OutlinedButton(
                              onPressed: () => _fichier(context, ref, 'ouvrir', fichier),
                              child: const Text('Ouvrir'),
                            ),
                            OutlinedButton(
                              onPressed: () => _fichier(context, ref, 'enregistrer', fichier),
                              child: const Text('Enregistrer sous'),
                            ),
                            OutlinedButton(
                              onPressed: () => _fichier(context, ref, 'partager', fichier),
                              child: const Text('Partager'),
                            ),
                          ]),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _fichier(BuildContext context, WidgetRef ref, String action, File fichier) async {
    final service = ref.read(fichierServiceProvider);
    final messager = ScaffoldMessenger.of(context);
    String? message;
    try {
      switch (action) {
        case 'ouvrir':
          if (!await service.ouvrir(fichier)) message = 'Aucune application ne peut ouvrir ce PDF.';
        case 'enregistrer':
          if (await service.enregistrerSous(fichier)) message = 'PDF enregistré.';
        default:
          await service.partager(fichier);
      }
    } catch (_) {
      message = 'L\'opération a échoué.';
      ref.invalidate(pdfRapportProvider(rapport.id));
    }
    if (message != null) messager.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _supprimer(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(rapportRepositoryProvider);
    final messager = ScaffoldMessenger.of(context);
    final conteneur = ProviderScope.containerOf(context);
    final confirme = await showDialog<bool>(
      context: context,
      builder: (dialogue) => AlertDialog(
        title: const Text('Supprimer ce rapport ?'),
        content: Text(rapport.nomFichier),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogue, false), child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogue, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirme != true) return;
    try {
      await repo.supprimer(rapport.id);
      conteneur.invalidate(historiqueRapportsProvider);
    } on AppException catch (e) {
      messager.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
