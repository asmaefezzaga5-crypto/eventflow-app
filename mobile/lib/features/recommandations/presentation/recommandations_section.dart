import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/graphql_client.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../evenements/domain/evenement.dart';
import '../../evenements/presentation/widgets.dart';
import '../data/recommandations_repository.dart';

final recommandationsRepositoryProvider = Provider<RecommandationsRepository>(
  (ref) => RecommandationsRepository(ref.watch(graphQLClientProvider)),
);

/// Événements conseillés (BF-08). Se recalcule quand l'utilisateur change.
final recommandationsProvider = FutureProvider<List<Evenement>>(
  (ref) async {
    final utilisateur = ref.watch(authControllerProvider).value;
    if (utilisateur == null) return [];
    return ref.watch(recommandationsRepositoryProvider).lister();
  },
  retry: (_, __) => null,
);

/// Bandeau horizontal « Pour vous » affiché en haut de l'accueil.
/// Reste invisible s'il n'y a rien à proposer ou en cas d'erreur.
class RecommandationsSection extends ConsumerWidget {
  const RecommandationsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final liste = ref.watch(recommandationsProvider).value ?? const [];
    if (liste.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.auto_awesome_rounded,
                size: 20, color: theme.colorScheme.secondary),
            const SizedBox(width: 8),
            Text('Pour vous',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            height: 200,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: liste.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _CarteReco(liste[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteReco extends StatelessWidget {
  const _CarteReco(this.e);

  final Evenement e;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 220,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/evenement/${e.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ImageEvenement(
                url: e.image, hauteur: 105, categorie: e.categorie?.nom),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.titre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('${e.dateDebut.day} ${moisCourt(e.dateDebut)} · ${e.ville ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
