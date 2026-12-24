import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/certificat.dart';
import '../providers/certificat_providers.dart';

/// Telechargement (avec progression), ouverture et enregistrement du PDF.
class ActionsPdf extends ConsumerWidget {
  const ActionsPdf({super.key, required this.certificat});

  final Certificat certificat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(telechargementProvider(certificat.numero));
    final fichier = etat.fichier;

    if (etat.enCours) {
      return Column(
        children: [
          LinearProgressIndicator(value: etat.progression),
          const SizedBox(height: 4),
          Text(etat.progression == null
              ? 'Téléchargement…'
              : 'Téléchargement ${(etat.progression! * 100).round()} %'),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (etat.erreur != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(etat.erreur!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (fichier == null)
              FilledButton.icon(
                key: Key('telecharger-${certificat.numero}'),
                onPressed: () => ref
                    .read(telechargementProvider(certificat.numero).notifier)
                    .telecharger(certificat),
                icon: const Icon(Icons.download),
                label: const Text('Télécharger le PDF'),
              )
            else ...[
              FilledButton.icon(
                onPressed: () => _agir(context, ref, fichier, ouvrir: true),
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('Ouvrir le PDF'),
              ),
              OutlinedButton.icon(
                onPressed: () => _agir(context, ref, fichier, ouvrir: false),
                icon: const Icon(Icons.save_alt),
                label: const Text('Enregistrer sous'),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Future<void> _agir(BuildContext context, WidgetRef ref, File fichier,
      {required bool ouvrir}) async {
    final service = ref.read(fichierServiceProvider);
    final messager = ScaffoldMessenger.of(context);
    String? message;
    try {
      if (ouvrir) {
        if (!await service.ouvrir(fichier)) {
          message = 'Impossible d\'ouvrir le PDF. Installez un lecteur PDF.';
        }
      } else if (await service.enregistrerSous(fichier)) {
        message = 'PDF enregistré.';
      }
    } catch (_) {
      message = 'L\'opération a échoué. Téléchargez à nouveau le certificat.';
      ref.invalidate(telechargementProvider(certificat.numero));
    }
    if (message != null) messager.showSnackBar(SnackBar(content: Text(message)));
  }
}
