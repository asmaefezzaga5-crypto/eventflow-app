import 'package:add_2_calendar/add_2_calendar.dart' as cal;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'features/avis/presentation/avis_section.dart';
import 'features/evenements/domain/evenement.dart';
import 'features/evenements/domain/meteo.dart';
import 'features/evenements/presentation/evenements_providers.dart';
import 'features/evenements/presentation/widgets.dart';

/// Favori, partage, calendrier, participants, meteo et avis d'un evenement.
class ComplementsEvenement extends ConsumerWidget {
  const ComplementsEvenement({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(evenementProvider(id)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (erreur, _) => ErreurAvecRetry(
            message: erreur.toString(),
            onRetry: () => ref.invalidate(evenementProvider(id)),
          ),
          data: (e) => _contenu(context, ref, e),
        );
  }

  Widget _contenu(BuildContext context, WidgetRef ref, Evenement e) {
    final estFavori =
        ref.watch(favorisProvider).valueOrNull?.any((f) => f.id == e.id) ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            IconButton.filledTonal(
              tooltip: estFavori ? 'Retirer des favoris' : 'Ajouter aux favoris',
              icon: Icon(estFavori ? Icons.favorite : Icons.favorite_border),
              onPressed: () async {
                final messager = ScaffoldMessenger.of(context);
                try {
                  await ref.read(favorisProvider.notifier).basculer(e);
                } catch (erreur) {
                  messager.showSnackBar(SnackBar(content: Text(erreur.toString())));
                }
              },
            ),
            IconButton.filledTonal(
              tooltip: 'Partager',
              icon: const Icon(Icons.share),
              onPressed: () => SharePlus.instance.share(ShareParams(
                subject: e.titre,
                text: '${e.titre}\n${formaterDateHeure(e.dateDebut)}\n${e.lieu}',
              )),
            ),
            IconButton.filledTonal(
              tooltip: 'Ajouter au calendrier',
              icon: const Icon(Icons.edit_calendar),
              onPressed: () => cal.Add2Calendar.addEvent2Cal(cal.Event(
                title: e.titre,
                description: e.description ?? '',
                location: e.lieu,
                startDate: e.dateDebut,
                endDate: e.dateFin,
              )),
            ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => context.push('/evenement/${e.id}/participants'),
          icon: const Icon(Icons.groups_2_outlined),
          label: const Text('Voir les participants'),
        ),
        if (e.aUnePosition) BlocMeteo(e.meteo),
        const SizedBox(height: 16),
        AvisSection(evenementId: e.id),
      ],
    );
  }
}

/// Météo prévue au lieu et à la date de l'événement (BF-09, alerte BF-37),
/// fournie par le backend (champ `meteo`).
class BlocMeteo extends StatelessWidget {
  const BlocMeteo(this.meteo);

  final Meteo? meteo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = meteo;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: m == null
            ? const Text(
                'Météo : prévisions disponibles jusqu\'à 15 jours avant l\'événement.')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Icon(m.icone, size: 36, color: theme.colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(m.libelle, style: theme.textTheme.titleMedium),
                          Text(
                              '${m.temperatureMin.round()}° / ${m.temperatureMax.round()}° · '
                              'pluie ${m.probabilitePluie} % · '
                              'vent ${m.ventKmh.round()} km/h',
                              style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ]),
                  if (m.alerte != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(children: [
                        Icon(Icons.warning_amber,
                            color: theme.colorScheme.onErrorContainer),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(m.alerte!,
                              style: TextStyle(
                                  color: theme.colorScheme.onErrorContainer)),
                        ),
                      ]),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
