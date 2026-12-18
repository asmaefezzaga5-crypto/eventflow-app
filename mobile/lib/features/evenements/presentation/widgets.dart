import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../domain/evenement.dart';
import 'evenements_providers.dart';

const _moisCourts = [
  'JAN', 'FÉV', 'MARS', 'AVR', 'MAI', 'JUIN',
  'JUIL', 'AOÛT', 'SEPT', 'OCT', 'NOV', 'DÉC',
];

String moisCourt(DateTime d) => _moisCourts[d.month - 1];

String heureCourte(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Image d'événement (ou un fond violet dégradé si absente / illisible).
class ImageEvenement extends StatelessWidget {
  const ImageEvenement({super.key, required this.url, this.hauteur = 140});

  final String? url;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final fond = Container(
      height: hauteur,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: Marque.degrade),
      child: const Icon(Icons.celebration_rounded,
          size: 56, color: Colors.white70),
    );
    if (url == null || !url!.startsWith('http')) return fond;
    return Image.network(
      url!,
      height: hauteur,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fond,
    );
  }
}

/// Message d'erreur avec bouton « Réessayer ».
class ErreurAvecRetry extends StatelessWidget {
  const ErreurAvecRetry(
      {super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ),
      ),
    );
  }
}

/// Carte d'un événement (accueil et favoris).
class CarteEvenement extends ConsumerWidget {
  const CarteEvenement(this.e, {super.key});

  final Evenement e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final position = ref.watch(positionProvider).value;
    final distance = position == null
        ? null
        : e.distanceDepuis(position.latitude, position.longitude);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/evenement/${e.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  ImageEvenement(url: e.image, hauteur: 170),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(top: 12, left: 12, child: _BadgeDate(e.dateDebut)),
                  if (e.categorie != null)
                    Positioned(
                        top: 12,
                        right: 12,
                        child: _PuceCategorie(e.categorie!.nom)),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.titre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Icon(Icons.schedule_rounded,
                          size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 6),
                      Text(formaterDateHeure(e.dateDebut),
                          style: theme.textTheme.bodySmall),
                    ]),
                    if (e.lieu.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(children: [
                        Icon(Icons.place_rounded,
                            size: 16, color: theme.colorScheme.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(e.lieu,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall),
                        ),
                        if (distance != null)
                          Text('${distance.round()} km',
                              style: theme.textTheme.labelMedium?.copyWith(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w700)),
                      ]),
                    ],
                    const SizedBox(height: 10),
                    _PastillePlaces(e),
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

class _BadgeDate extends StatelessWidget {
  const _BadgeDate(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${date.day}',
              style: const TextStyle(
                  fontSize: 20,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: Marque.violet)),
          Text(moisCourt(date),
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.black54)),
        ],
      ),
    );
  }
}

class _PuceCategorie extends StatelessWidget {
  const _PuceCategorie(this.nom);

  final String nom;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Marque.violet,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(nom,
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }
}

class _PastillePlaces extends StatelessWidget {
  const _PastillePlaces(this.e);

  final Evenement e;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final couleur = e.complet ? scheme.error : const Color(0xFF16A34A);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: couleur.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.event_seat_rounded, size: 14, color: couleur),
          const SizedBox(width: 6),
          Text(
            e.complet ? 'Complet' : '${e.placesDisponibles} places disponibles',
            style: TextStyle(
                color: couleur, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}
