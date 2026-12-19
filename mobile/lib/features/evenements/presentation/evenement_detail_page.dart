import 'package:add_2_calendar/add_2_calendar.dart' as cal;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme.dart';
import '../../avis/presentation/avis_section.dart';
import '../domain/evenement.dart';
import '../domain/meteo.dart';
import 'evenements_providers.dart';
import 'widgets.dart';

/// Détail d'un événement : infos, météo, favoris, calendrier.
class EvenementDetailPage extends ConsumerWidget {
  const EvenementDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evenement = ref.watch(evenementProvider(id));
    final e = evenement.value;
    final estFavori = e != null &&
        (ref.watch(favorisProvider).value?.any((f) => f.id == e.id) ?? false);

    Future<void> basculerFavori(Evenement ev) async {
      final messager = ScaffoldMessenger.of(context);
      try {
        await ref.read(favorisProvider.notifier).basculer(ev);
      } catch (err) {
        messager.showSnackBar(SnackBar(content: Text(err.toString())));
      }
    }

    return Scaffold(
      body: evenement.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _BoutonRond(
                    icone: Icons.arrow_back_rounded,
                    infobulle: 'Retour',
                    onTap: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
              Expanded(
                child: ErreurAvecRetry(
                  message: err.toString(),
                  onRetry: () => ref.invalidate(evenementProvider(id)),
                ),
              ),
            ],
          ),
        ),
        data: (ev) => _Contenu(
          ev,
          estFavori: estFavori,
          onFavori: () => basculerFavori(ev),
          onPartager: () => SharePlus.instance.share(ShareParams(
            subject: ev.titre,
            text: '${ev.titre}\n${formaterDateHeure(ev.dateDebut)}'
                '${ev.lieu.isEmpty ? '' : '\n${ev.lieu}'}\n'
                'Découvre cet événement sur EventFlow !',
          )),
          onCalendrier: () => cal.Add2Calendar.addEvent2Cal(cal.Event(
            title: ev.titre,
            description: ev.description ?? '',
            location: ev.lieu,
            startDate: ev.dateDebut,
            endDate: ev.dateFin,
          )),
        ),
      ),
      bottomNavigationBar: e == null ? null : _BarreReservation(e),
    );
  }
}

/// Barre fixe en bas : places restantes + bouton Réserver.
class _BarreReservation extends StatelessWidget {
  const _BarreReservation(this.e);

  final Evenement e;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Places restantes',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant)),
                  Text('${e.placesDisponibles}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.primary)),
                ],
              ),
              const SizedBox(width: 20),
              Expanded(
                child: FilledButton.icon(
                  // La réservation est développée par la binôme.
                  onPressed: e.complet
                      ? null
                      : () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Réservation : bientôt.')),
                          ),
                  icon: const Icon(Icons.confirmation_number_outlined),
                  label: Text(e.complet ? 'Complet' : 'Réserver'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoutonRond extends StatelessWidget {
  const _BoutonRond({
    required this.icone,
    required this.infobulle,
    required this.onTap,
    this.couleur,
  });

  final IconData icone;
  final String infobulle;
  final VoidCallback onTap;
  final Color? couleur;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: infobulle,
        onPressed: onTap,
        icon: Icon(icone, color: couleur ?? Colors.black87),
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu(
    this.e, {
    required this.estFavori,
    required this.onFavori,
    required this.onCalendrier,
    required this.onPartager,
  });

  final Evenement e;
  final bool estFavori;
  final VoidCallback onFavori;
  final VoidCallback onCalendrier;
  final VoidCallback onPartager;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final taux = e.capacite == 0
        ? 0.0
        : ((e.capacite - e.placesDisponibles) / e.capacite)
            .clamp(0.0, 1.0)
            .toDouble();

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            ImageEvenement(
                url: e.image, hauteur: 300, categorie: e.categorie?.nom),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      _BoutonRond(
                        icone: Icons.arrow_back_rounded,
                        infobulle: 'Retour',
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const Spacer(),
                      _BoutonRond(
                        icone: estFavori
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        couleur: estFavori ? Colors.redAccent : null,
                        infobulle: estFavori
                            ? 'Retirer des favoris'
                            : 'Ajouter aux favoris',
                        onTap: onFavori,
                      ),
                      const SizedBox(width: 8),
                      _BoutonRond(
                        icone: Icons.ios_share_rounded,
                        infobulle: 'Partager',
                        onTap: onPartager,
                      ),
                      const SizedBox(width: 8),
                      _BoutonRond(
                        icone: Icons.edit_calendar_rounded,
                        infobulle: 'Ajouter au calendrier',
                        onTap: onCalendrier,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Transform.translate(
          offset: const Offset(0, -28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e.categorie != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(e.categorie!.nom,
                        style: TextStyle(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12)),
                  ),
                const SizedBox(height: 10),
                Text(e.titre,
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _CarteInfo(
                        icone: Icons.calendar_month_rounded,
                        titre: 'Date',
                        ligne1: '${e.dateDebut.day} ${moisCourt(e.dateDebut)} ${e.dateDebut.year}',
                        ligne2:
                            '${heureCourte(e.dateDebut)} – ${heureCourte(e.dateFin)}',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CarteInfo(
                        icone: Icons.place_rounded,
                        titre: 'Lieu',
                        ligne1: e.ville ?? '—',
                        ligne2: e.adresse ?? '',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('Remplissage',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text(
                              e.complet
                                  ? 'Complet (${e.capacite} places)'
                                  : '${e.placesDisponibles} / ${e.capacite} places libres',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: taux,
                            minHeight: 8,
                            backgroundColor:
                                theme.colorScheme.primary.withValues(alpha: 0.12),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (e.organisateurNom != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Marque.violet,
                        child: Text(
                          e.organisateurNom!.isEmpty
                              ? '?'
                              : e.organisateurNom![0].toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Organisé par',
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                          Text(e.organisateurNom!,
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => context.push('/evenement/${e.id}/participants'),
                  icon: const Icon(Icons.groups_2_outlined),
                  label: const Text('Voir les participants'),
                ),
                if (e.aUnePosition) ...[
                  const SizedBox(height: 16),
                  _BlocMeteo(e.meteo),
                ],
                if (e.description != null && e.description!.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Text('À propos',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(e.description!, style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 24),
                AvisSection(evenementId: e.id),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CarteInfo extends StatelessWidget {
  const _CarteInfo({
    required this.icone,
    required this.titre,
    required this.ligne1,
    required this.ligne2,
  });

  final IconData icone;
  final String titre;
  final String ligne1;
  final String ligne2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icone, size: 20, color: theme.colorScheme.primary),
            ),
            const SizedBox(height: 10),
            Text(titre,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            Text(ligne1,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            if (ligne2.isNotEmpty)
              Text(ligne2,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Météo prévue au lieu et à la date de l'événement (BF-09, alerte BF-37),
/// fournie par le backend (champ `meteo`).
class _BlocMeteo extends StatelessWidget {
  const _BlocMeteo(this.meteo);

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
