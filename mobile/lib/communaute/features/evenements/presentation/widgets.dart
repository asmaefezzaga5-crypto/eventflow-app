import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config.dart';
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

/// Adresse complète d'une image : une URL http(s) reste telle quelle ; un chemin du
/// serveur (ex. /images/evenements/1.jpg) est complété avec l'adresse de l'API.
String? urlImage(String? url) {
  if (url == null || url.isEmpty) return null;
  if (url.startsWith('http')) return url;
  if (url.startsWith('/')) {
    final api = Uri.parse(Config.apiUrl);
    return Uri(
            scheme: api.scheme,
            host: api.host,
            port: api.hasPort ? api.port : null,
            path: url)
        .toString();
  }
  return null;
}

/// Image d'événement. Tant que la photo charge (ou si elle est absente ou
/// illisible), on affiche une illustration colorée propre à la catégorie.
class ImageEvenement extends StatelessWidget {
  const ImageEvenement(
      {super.key, required this.url, this.hauteur = 140, this.categorie});

  final String? url;
  final double hauteur;
  final String? categorie;

  @override
  Widget build(BuildContext context) {
    final fond = _IllustrationCategorie(categorie: categorie, hauteur: hauteur);
    final adresse = urlImage(url);
    if (adresse == null) return fond;
    return SizedBox(
      height: hauteur,
      width: double.infinity,
      child: Image.network(
        adresse,
        height: hauteur,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (_, enfant, progression) =>
            progression == null ? enfant : fond,
        errorBuilder: (_, __, ___) => fond,
      ),
    );
  }
}

class _StyleCategorie {
  const _StyleCategorie(this.icone, this.couleurs);
  final IconData icone;
  final List<Color> couleurs;
}

_StyleCategorie _styleDe(String? nom) {
  final n = (nom ?? '').toLowerCase();
  bool a(List<String> mots) => mots.any(n.contains);
  if (a(['univers', 'etud', 'étud', 'acad'])) {
    return const _StyleCategorie(
        Icons.school_rounded, [Color(0xFF8B5CF6), Color(0xFF3B0F7A)]);
  }
  if (a(['sport'])) {
    return const _StyleCategorie(
        Icons.sports_soccer_rounded, [Color(0xFF22C55E), Color(0xFF14532D)]);
  }
  if (a(['music', 'musiq', 'concert', 'festival'])) {
    return const _StyleCategorie(
        Icons.music_note_rounded, [Color(0xFFFB923C), Color(0xFF9A3412)]);
  }
  if (a(['cultur', 'art', 'cin', 'théâtre', 'theatre', 'expo'])) {
    return const _StyleCategorie(
        Icons.theater_comedy_rounded, [Color(0xFFEC4899), Color(0xFF7E1D5C)]);
  }
  if (a(['conf', 'tech', 'info', 'intelligence', 'numer', 'numér'])) {
    return const _StyleCategorie(
        Icons.memory_rounded, [Color(0xFF38BDF8), Color(0xFF0C4A6E)]);
  }
  if (a(['nature', 'randon', 'voyage', 'aventure'])) {
    return const _StyleCategorie(
        Icons.terrain_rounded, [Color(0xFF2DD4BF), Color(0xFF134E4A)]);
  }
  return const _StyleCategorie(
      Icons.celebration_rounded, [Color(0xFF8B5CF6), Color(0xFF3B0F7A)]);
}

class _IllustrationCategorie extends StatelessWidget {
  const _IllustrationCategorie({required this.categorie, required this.hauteur});

  final String? categorie;
  final double hauteur;

  @override
  Widget build(BuildContext context) {
    final style = _styleDe(categorie);
    final taille = hauteur * 0.45 > 84 ? 84.0 : hauteur * 0.45;
    return Container(
      height: hauteur,
      width: double.infinity,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: style.couleurs,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -hauteur * 0.15,
            top: -hauteur * 0.25,
            child: Container(
              width: hauteur * 0.9,
              height: hauteur * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            left: -hauteur * 0.2,
            bottom: -hauteur * 0.4,
            child: Container(
              width: hauteur * 0.9,
              height: hauteur * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Center(
            child: Icon(style.icone,
                size: taille, color: Colors.white.withValues(alpha: 0.88)),
          ),
        ],
      ),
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
    final position = ref.watch(positionProvider).valueOrNull;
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
                  ImageEvenement(
                url: e.image, hauteur: 170, categorie: e.categorie?.nom),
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
