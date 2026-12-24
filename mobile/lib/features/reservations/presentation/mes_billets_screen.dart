import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../core/formats.dart';
import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../events/presentation/evenements_providers.dart';
import '../domain/reservation.dart';
import 'reservations_providers.dart';

class MesBilletsScreen extends ConsumerStatefulWidget {
  const MesBilletsScreen({super.key, this.intervalleSynchro = const Duration(seconds: 15)});

  /// Delai entre deux tentatives de synchronisation tant que l'application est hors connexion.
  final Duration intervalleSynchro;

  @override
  ConsumerState<MesBilletsScreen> createState() => _MesBilletsScreenState();
}

class _MesBilletsScreenState extends ConsumerState<MesBilletsScreen> {
  String? _annulationEnCoursId;
  Timer? _synchro;

  @override
  void initState() {
    super.initState();
    // listenManual accepte fireImmediately (contrairement a ref.listen) : l'etat initial est pris en compte
    ref.listenManual<bool>(
      billetsHorsConnexionProvider,
      (_, hors) => _planifierSynchro(hors),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _synchro?.cancel();
    super.dispose();
  }

  /// Hors connexion : on retente la lecture a intervalle regulier ; des qu'elle reussit, le bandeau disparait.
  void _planifierSynchro(bool horsConnexion) {
    _synchro?.cancel();
    _synchro = null;
    if (!horsConnexion) return;
    _synchro = Timer.periodic(widget.intervalleSynchro, (_) {
      if (!mounted) return;
      ref.invalidate(mesReservationsProvider);
      ref.invalidate(mesBilletsProvider);
    });
  }

  Future<void> _annuler(Reservation reservation) async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: const Text('Annuler la réservation ?'),
        content: Text(
          'Voulez-vous annuler votre réservation de ${reservation.nombrePlaces} place(s) '
          'pour « ${reservation.evenement.titre} » ?\n\n'
          'Vos billets seront annulés et les places libérées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexte, false),
            child: const Text('Conserver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexte, true),
            child: const Text('Annuler la réservation'),
          ),
        ],
      ),
    );

    if (confirme != true || !mounted) return;

    setState(() => _annulationEnCoursId = reservation.id);
    try {
      await ref.read(reservationRepositoryProvider).annuler(reservation.id);

      ref.invalidate(mesReservationsProvider);
      ref.invalidate(mesBilletsProvider);
      ref.invalidate(evenementDetailProvider(reservation.evenement.id));
      if (reservation.evenement.placesNumerotees) {
        ref.invalidate(planSalleProvider(reservation.evenement.id));
      }
      ref.read(evenementsListeProvider.notifier).charger();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Réservation pour « ${reservation.evenement.titre} » annulée.'),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: Text(e.message),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: const Text('Une erreur inattendue est survenue.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _annulationEnCoursId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.participant) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mes billets')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux participants.',
        ),
      );
    }

    final horsConnexion = ref.watch(billetsHorsConnexionProvider);
    final liste = ref.watch(mesReservationsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes billets'),
        actions: [
          IconButton(
            key: const Key('mes-certificats'),
            tooltip: 'Mes certificats',
            onPressed: () => context.push('/billets/certificats'),
            icon: const Icon(Icons.workspace_premium_outlined),
          ),
          IconButton(
            key: const Key('ma-liste-attente'),
            tooltip: 'Ma liste d\'attente',
            onPressed: () => context.push('/billets/attente'),
            icon: const Icon(Icons.hourglass_top_outlined),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () {
              ref.invalidate(mesReservationsProvider);
              ref.invalidate(mesBilletsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          if (horsConnexion)
            const InfoBanner(
              message: 'Hors connexion : billets enregistrés sur cet appareil. '
                  'L\'accès est toujours vérifié par le serveur.',
            ),
          Expanded(
            child: liste.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesReservationsProvider),
        ),
        data: (reservations) {
          if (reservations.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(mesReservationsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  EmptyView(
                    icone: Icons.confirmation_number_outlined,
                    message: 'Vous n\'avez pas encore de réservation.',
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(mesReservationsProvider.future),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: reservations.length,
              itemBuilder: (context, index) {
                final r = reservations[index];
                return _ReservationCard(
                  reservation: r,
                  enCours: _annulationEnCoursId == r.id,
                  desactive: _annulationEnCoursId != null,
                  onTapEvenement: () => context.push('/evenements/${r.evenement.id}'),
                  onOuvrirBillet: (id) => context.push('/billets/$id'),
                  onAnnuler: () => _annuler(r),
                );
              },
            ),
          );
        },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationCard extends StatelessWidget {
  const _ReservationCard({
    required this.reservation,
    required this.enCours,
    required this.desactive,
    required this.onTapEvenement,
    required this.onAnnuler,
    required this.onOuvrirBillet,
  });

  final Reservation reservation;
  final bool enCours;
  final bool desactive;
  final VoidCallback onTapEvenement;
  final VoidCallback onAnnuler;
  final void Function(String billetId) onOuvrirBillet;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;
    final ev = reservation.evenement;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onTapEvenement,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ev.titre, style: texte.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          formatDateHeure(ev.dateDebut),
                          style: TextStyle(color: couleurs.onSurfaceVariant),
                        ),
                        if (ev.ville != null && ev.ville!.isNotEmpty)
                          Text(
                            ev.ville!,
                            style: TextStyle(color: couleurs.onSurfaceVariant, fontSize: 13),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _StatutReservationChip(statut: reservation.statut),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(
                  avatar: const Icon(Icons.people_outline, size: 16),
                  label: Text('${reservation.nombrePlaces} place(s)'),
                  visualDensity: VisualDensity.compact,
                ),
                Chip(
                  avatar: const Icon(Icons.schedule, size: 16),
                  label: Text('Réservé le ${formatDateCourte(reservation.dateReservation)}'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (reservation.billets.isNotEmpty) ...[
              const Divider(height: 20),
              Text('Billets', style: texte.titleSmall),
              const SizedBox(height: 6),
              for (final billet in reservation.billets)
                InkWell(
                  key: Key('billet-${billet.id}'),
                  onTap: () => onOuvrirBillet(billet.id),
                  child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.qr_code_2,
                        size: 20,
                        color: billet.statut == 'ANNULE' ? couleurs.outline : couleurs.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              billet.siege != null
                                  ? 'Siège ${billet.siege!.libelle}'
                                  : 'Billet #${billet.id}',
                              style: const TextStyle(fontWeight: FontWeight.w500),
                            ),
                            Text(
                              billet.statut == 'VALIDE'
                                  ? 'Touchez pour afficher le QR code'
                                  : 'Touchez pour voir le détail',
                              style: TextStyle(fontSize: 11, color: couleurs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatutBilletLabel(statut: billet.statut),
                    ],
                  ),
                  ),
                ),
            ],
            if (reservation.peutEtreAnnulee) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: desactive ? null : onAnnuler,
                  style: OutlinedButton.styleFrom(foregroundColor: couleurs.error),
                  icon: enCours
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cancel_outlined),
                  label: Text(enCours ? 'Annulation...' : 'Annuler la réservation'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatutReservationChip extends StatelessWidget {
  const _StatutReservationChip({required this.statut});

  final String statut;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final confirmee = statut == 'CONFIRMEE';
    return Chip(
      label: Text(
        confirmee ? 'Confirmée' : 'Annulée',
        style: TextStyle(
          color: confirmee ? couleurs.onPrimaryContainer : couleurs.onErrorContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: confirmee ? couleurs.primaryContainer : couleurs.errorContainer,
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _StatutBilletLabel extends StatelessWidget {
  const _StatutBilletLabel({required this.statut});

  final String statut;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final (String libelle, Color couleur) = switch (statut) {
      'VALIDE' => ('Confirmé', couleurs.primary),
      'UTILISE' => ('Utilisé', couleurs.tertiary),
      'ANNULE' => ('Annulé', couleurs.error),
      'EXPIRE' => ('Expiré', couleurs.outline),
      _ => (statut, couleurs.onSurfaceVariant),
    };
    return Text(
      libelle,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: couleur),
    );
  }
}
