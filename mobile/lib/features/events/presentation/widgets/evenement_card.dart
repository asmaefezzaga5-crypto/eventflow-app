import 'package:flutter/material.dart';

import '../../../../core/formats.dart';
import '../../domain/evenement.dart';

IconData iconeCategorie(String? nom) {
  switch (nom) {
    case 'Universitaire':
      return Icons.school_outlined;
    case 'Culturel':
      return Icons.theater_comedy_outlined;
    case 'Sportif':
      return Icons.sports_soccer_outlined;
    case 'Professionnel':
      return Icons.business_center_outlined;
    default:
      return Icons.event_outlined;
  }
}

class EvenementCard extends StatelessWidget {
  const EvenementCard({
    super.key,
    required this.evenement,
    required this.onTap,
    this.afficherStatut = false,
    this.footer,
  });

  final Evenement evenement;
  final VoidCallback onTap;
  final bool afficherStatut;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 88,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [couleurs.primaryContainer, couleurs.tertiaryContainer],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: 16,
                    bottom: 8,
                    child: Icon(iconeCategorie(evenement.categorie?.nom),
                        size: 56, color: couleurs.onPrimaryContainer.withAlpha(120)),
                  ),
                  Positioned(
                    left: 16,
                    top: 12,
                    child: Chip(
                      label: Text(evenement.categorie?.nom ?? 'Événement'),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: couleurs.surface.withAlpha(200),
                    ),
                  ),
                  if (afficherStatut)
                    Positioned(
                      right: 12,
                      top: 12,
                      child: StatutEvenementBadge(statut: evenement.statut),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(evenement.titre, style: texte.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  _Ligne(icone: Icons.schedule, texte: formatDateHeure(evenement.dateDebut)),
                  if (evenement.ville != null) ...[
                    const SizedBox(height: 4),
                    _Ligne(icone: Icons.place_outlined, texte: evenement.ville!),
                  ],
                  if (afficherStatut && evenement.organisateurNom != null) ...[
                    const SizedBox(height: 4),
                    _Ligne(icone: Icons.person_outline, texte: evenement.organisateurNom!),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      _PlacesChip(evenement: evenement),
                      if (evenement.placesNumerotees)
                        const Chip(
                          avatar: Icon(Icons.event_seat_outlined, size: 16),
                          label: Text('Places numérotées'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  if (footer != null) ...[
                    const SizedBox(height: 12),
                    footer!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StatutEvenementBadge extends StatelessWidget {
  const StatutEvenementBadge({super.key, required this.statut});

  final String statut;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final (String libelle, IconData icone, Color fond, Color texte) = switch (statut) {
      'EN_ATTENTE' => (
          'En attente',
          Icons.hourglass_top,
          couleurs.tertiaryContainer,
          couleurs.onTertiaryContainer,
        ),
      'APPROUVE' => (
          'Approuvé',
          Icons.check_circle_outline,
          couleurs.primaryContainer,
          couleurs.onPrimaryContainer,
        ),
      'MASQUE' => (
          'Masqué',
          Icons.visibility_off_outlined,
          couleurs.surfaceContainerHighest,
          couleurs.onSurfaceVariant,
        ),
      'ANNULE' => (
          'Annulé',
          Icons.cancel_outlined,
          couleurs.errorContainer,
          couleurs.onErrorContainer,
        ),
      'TERMINE' => (
          'Terminé',
          Icons.event_available_outlined,
          couleurs.secondaryContainer,
          couleurs.onSecondaryContainer,
        ),
      _ => (
          statut,
          Icons.info_outline,
          couleurs.surfaceContainerHighest,
          couleurs.onSurfaceVariant,
        ),
    };

    return Chip(
      avatar: Icon(icone, size: 16, color: texte),
      label: Text(libelle, style: TextStyle(color: texte, fontWeight: FontWeight.w600)),
      backgroundColor: fond,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _Ligne extends StatelessWidget {
  const _Ligne({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    final couleur = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icone, size: 18, color: couleur),
        const SizedBox(width: 6),
        Expanded(child: Text(texte, style: TextStyle(color: couleur))),
      ],
    );
  }
}

class _PlacesChip extends StatelessWidget {
  const _PlacesChip({required this.evenement});

  final Evenement evenement;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final complet = evenement.estComplet;
    return Chip(
      avatar: Icon(complet ? Icons.block : Icons.people_outline,
          size: 16, color: complet ? couleurs.onErrorContainer : null),
      label: Text(complet ? 'Complet' : '${evenement.placesDisponibles} places'),
      backgroundColor: complet ? couleurs.errorContainer : null,
      labelStyle: TextStyle(color: complet ? couleurs.onErrorContainer : null),
      visualDensity: VisualDensity.compact,
    );
  }
}
