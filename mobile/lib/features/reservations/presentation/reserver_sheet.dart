import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors.dart';
import '../../../core/formats.dart';
import '../../../shared/widgets.dart';
import '../../events/domain/evenement.dart';
import '../../events/presentation/evenements_providers.dart';
import '../domain/reservation.dart';
import 'reservations_providers.dart';

/// Ouvre la feuille de reservation pour un evenement approuve avec places disponibles.
Future<Reservation?> ouvrirFeuilleReservation(
  BuildContext context,
  Evenement evenement,
) {
  return showModalBottomSheet<Reservation>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ReservationSheet(evenement: evenement),
  );
}

class _ReservationSheet extends ConsumerStatefulWidget {
  const _ReservationSheet({required this.evenement});

  final Evenement evenement;

  @override
  ConsumerState<_ReservationSheet> createState() => _ReservationSheetState();
}

class _ReservationSheetState extends ConsumerState<_ReservationSheet> {
  static const int _maxParReservation = 10;

  int _nombrePlaces = 1;
  bool _attributionAuto = false;
  final List<Siege> _siegesChoisis = [];
  bool _enCours = false;
  String? _erreur;

  int get _maxAutorise => max(1, min(_maxParReservation, widget.evenement.placesDisponibles));

  void _changerPlaces(int nouveau) {
    final borne = nouveau.clamp(1, _maxAutorise);
    setState(() {
      _nombrePlaces = borne;
      _erreur = null;
      while (_siegesChoisis.length > borne) {
        _siegesChoisis.removeLast();
      }
    });
  }

  void _basculerSiege(Siege siege) {
    if (siege.occupe || _enCours) return;
    setState(() {
      _erreur = null;
      final deja = _siegesChoisis.any((s) => s.id == siege.id);
      if (deja) {
        _siegesChoisis.removeWhere((s) => s.id == siege.id);
      } else if (_siegesChoisis.length < _nombrePlaces) {
        _siegesChoisis.add(siege);
      } else {
        _erreur = 'Vous avez déjà sélectionné $_nombrePlaces siège(s).';
      }
    });
  }

  Future<void> _confirmerEtReserver() async {
    final numerote = widget.evenement.placesNumerotees;
    if (numerote && !_attributionAuto && _siegesChoisis.length != _nombrePlaces) {
      setState(() {
        _erreur = 'Sélectionnez exactement $_nombrePlaces siège(s) ou activez l\'attribution automatique.';
      });
      return;
    }

    final siegesLibelles = _siegesChoisis.map((s) => s.libelle).join(', ');
    final resumeSieges = !numerote
        ? 'Placement libre'
        : (_attributionAuto ? 'Attribution automatique des premiers sièges libres' : 'Sièges : $siegesLibelles');

    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Confirmer la réservation ?'),
        content: Text(
          'Événement : ${widget.evenement.titre}\n'
          'Date : ${formatDateHeure(widget.evenement.dateDebut)}\n'
          'Nombre de places : $_nombrePlaces\n'
          '$resumeSieges',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexte, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexte, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );

    if (confirme != true || !mounted) return;

    setState(() {
      _enCours = true;
      _erreur = null;
    });

    try {
      final reservation = await ref.read(reservationRepositoryProvider).reserver(
            evenementId: widget.evenement.id,
            nombrePlaces: _nombrePlaces,
            siegeIds: (numerote && !_attributionAuto)
                ? _siegesChoisis.map((s) => s.id).toList()
                : null,
          );

      ref.invalidate(mesReservationsProvider);
      ref.invalidate(mesBilletsProvider);
      ref.invalidate(evenementDetailProvider(widget.evenement.id));
      if (numerote) {
        ref.invalidate(planSalleProvider(widget.evenement.id));
      }
      ref.read(evenementsListeProvider.notifier).charger();

      if (!mounted) return;
      Navigator.pop(context, reservation);
    } on AppException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } catch (_) {
      if (mounted) setState(() => _erreur = 'Une erreur inattendue est survenue.');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;
    final evenement = widget.evenement;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Réserver des places', style: texte.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        evenement.titre,
                        style: TextStyle(color: couleurs.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _enCours ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nombre de places', style: texte.titleSmall),
                      Text(
                        '${evenement.placesDisponibles} disponible(s) · max $_maxAutorise',
                        style: TextStyle(color: couleurs.onSurfaceVariant, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Diminuer',
                  onPressed: (_enCours || _nombrePlaces <= 1)
                      ? null
                      : () => _changerPlaces(_nombrePlaces - 1),
                  icon: const Icon(Icons.remove),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$_nombrePlaces', style: texte.titleMedium),
                ),
                IconButton.outlined(
                  tooltip: 'Augmenter',
                  onPressed: (_enCours || _nombrePlaces >= _maxAutorise)
                      ? null
                      : () => _changerPlaces(_nombrePlaces + 1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (evenement.placesNumerotees) ...[
              const Divider(height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Attribution automatique des sièges'),
                subtitle: const Text('Attribue les premiers sièges libres'),
                value: _attributionAuto,
                onChanged: _enCours
                    ? null
                    : (v) => setState(() {
                          _attributionAuto = v;
                          _erreur = null;
                        }),
              ),
              if (!_attributionAuto)
                Flexible(
                  child: _PlanSalleSelecteur(
                    evenementId: evenement.id,
                    nombreRequis: _nombrePlaces,
                    siegesChoisis: _siegesChoisis,
                    onTapSiege: _basculerSiege,
                  ),
                ),
            ],
            if (_erreur != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: couleurs.errorContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _erreur!,
                  style: TextStyle(color: couleurs.onErrorContainer),
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _enCours ? null : _confirmerEtReserver,
              icon: _enCours
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.confirmation_number_outlined),
              label: Text(_enCours ? 'Réservation en cours...' : 'Réserver $_nombrePlaces place(s)'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanSalleSelecteur extends ConsumerWidget {
  const _PlanSalleSelecteur({
    required this.evenementId,
    required this.nombreRequis,
    required this.siegesChoisis,
    required this.onTapSiege,
  });

  final String evenementId;
  final int nombreRequis;
  final List<Siege> siegesChoisis;
  final ValueChanged<Siege> onTapSiege;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(planSalleProvider(evenementId));
    final couleurs = Theme.of(context).colorScheme;

    return planAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: LoadingView(),
      ),
      error: (erreur, _) => ErrorView(
        message: erreur is AppException ? erreur.message : 'Impossible de charger le plan de salle.',
        onRetry: () => ref.invalidate(planSalleProvider(evenementId)),
      ),
      data: (plan) {
        if (plan == null || plan.sieges.isEmpty) {
          return const EmptyView(
            icone: Icons.event_seat_outlined,
            message: 'Aucun plan de salle disponible.',
          );
        }

        final parRangee = <String, List<Siege>>{};
        for (final s in plan.sieges) {
          parRangee.putIfAbsent(s.rangee, () => []).add(s);
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Choisissez $nombreRequis siège(s) (${siegesChoisis.length}/$nombreRequis)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (siegesChoisis.isNotEmpty)
                  Text(
                    siegesChoisis.map((s) => s.libelle).join(', '),
                    style: TextStyle(
                      color: couleurs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in parRangee.entries)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  entry.key,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                              for (final siege in entry.value)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: _SiegeBouton(
                                    siege: siege,
                                    selectionne: siegesChoisis.any((s) => s.id == siege.id),
                                    onTap: () => onTapSiege(siege),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              children: [
                _Legende(couleur: couleurs.surfaceContainerHighest, libelle: 'Libre'),
                _Legende(couleur: couleurs.primary, libelle: 'Sélectionné'),
                _Legende(couleur: couleurs.errorContainer, libelle: 'Occupé'),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _SiegeBouton extends StatelessWidget {
  const _SiegeBouton({
    required this.siege,
    required this.selectionne,
    required this.onTap,
  });

  final Siege siege;
  final bool selectionne;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final Color fond;
    final Color texte;
    if (siege.occupe) {
      fond = couleurs.errorContainer;
      texte = couleurs.onErrorContainer;
    } else if (selectionne) {
      fond = couleurs.primary;
      texte = couleurs.onPrimary;
    } else {
      fond = couleurs.surfaceContainerHighest;
      texte = couleurs.onSurface;
    }

    return InkWell(
      onTap: siege.occupe ? null : onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 34,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fond,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '${siege.numero}',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: texte),
        ),
      ),
    );
  }
}

class _Legende extends StatelessWidget {
  const _Legende({required this.couleur, required this.libelle});

  final Color couleur;
  final String libelle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: couleur, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 4),
        Text(libelle, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
