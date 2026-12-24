import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors.dart';
import '../../../../shared/widgets.dart';
import '../../domain/evenement.dart';
import '../creer_evenement_screen.dart';
import '../evenements_providers.dart';

/// Formulaire de modification prerempli. Si l'evenement n'est pas fourni (lien direct), il est recharge.
class ModifierEvenementScreen extends ConsumerWidget {
  const ModifierEvenementScreen({super.key, required this.id, this.evenement});

  final String id;
  final Evenement? evenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connu = evenement;
    if (connu != null) return CreerEvenementScreen(evenement: connu);

    return ref.watch(evenementDetailProvider(id)).when(
          data: (e) => CreerEvenementScreen(evenement: e),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Modifier l\'événement')),
            body: const LoadingView(),
          ),
          error: (erreur, _) => Scaffold(
            appBar: AppBar(title: const Text('Modifier l\'événement')),
            body: ErrorView(
              message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
              onRetry: () => ref.invalidate(evenementDetailProvider(id)),
            ),
          ),
        );
  }
}
