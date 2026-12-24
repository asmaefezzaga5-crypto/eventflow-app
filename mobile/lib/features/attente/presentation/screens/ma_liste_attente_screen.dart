import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../events/presentation/evenements_providers.dart';
import '../../../reservations/presentation/reservations_providers.dart';
import '../../domain/entities/attente.dart';
import '../providers/attente_providers.dart';

/// Route /billets/attente : « Ma liste d'attente », reservee aux participants.
class MaListeAttenteScreen extends ConsumerWidget {
  const MaListeAttenteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.participant) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ma liste d\'attente')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux participants.',
        ),
      );
    }
    return const MaListeAttenteView();
  }
}

/// Liste des demandes du participant (testable sans authentification). Se rafraichit toute seule : position,
/// proposition de place et echeance evoluent sans action de l'utilisateur.
class MaListeAttenteView extends ConsumerStatefulWidget {
  const MaListeAttenteView({super.key, this.intervalle = const Duration(seconds: 30)});

  final Duration intervalle;

  @override
  ConsumerState<MaListeAttenteView> createState() => _MaListeAttenteViewState();
}

class _MaListeAttenteViewState extends ConsumerState<MaListeAttenteView> with WidgetsBindingObserver {
  Timer? _minuteur;
  bool _auPremierPlan = true;
  String? _actionEnCoursId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _minuteur = Timer.periodic(widget.intervalle, (_) {
      if (_auPremierPlan && mounted && _actionEnCoursId == null) ref.invalidate(mesDemandesAttenteProvider);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _minuteur?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState etat) {
    final avant = _auPremierPlan;
    _auPremierPlan = etat == AppLifecycleState.resumed;
    if (_auPremierPlan && !avant && mounted) ref.invalidate(mesDemandesAttenteProvider);
  }

  void _actualiserApresChangement(String evenementId, {bool reservation = false}) {
    ref.invalidate(mesDemandesAttenteProvider);
    ref.invalidate(evenementDetailProvider(evenementId));
    ref.invalidate(evenementsListeProvider);
    if (reservation) {
      ref.invalidate(mesReservationsProvider);
      ref.invalidate(mesBilletsProvider);
    }
  }

  Future<void> _executer(DemandeAttenteParticipant demande, Future<void> Function() action, String succes,
      {bool reservation = false}) async {
    setState(() => _actionEnCoursId = demande.id);
    try {
      await action();
      _actualiserApresChangement(demande.evenement.id, reservation: reservation);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(succes)));
    } on AppException catch (e) {
      _actualiserApresChangement(demande.evenement.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: Theme.of(context).colorScheme.error, content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: const Text('Une erreur inattendue est survenue.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _actionEnCoursId = null);
    }
  }

  Future<void> _quitter(DemandeAttenteParticipant demande) async {
    final proposee = demande.estProposee;
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text(proposee ? 'Refuser la place ?' : 'Quitter la liste d\'attente ?'),
        content: Text(proposee
            ? 'La place proposée pour « ${demande.evenement.titre} » sera proposée au participant suivant.'
            : 'Vous perdrez votre position pour « ${demande.evenement.titre} ».'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(contexte, false), child: const Text('Conserver')),
          FilledButton(
            key: const Key('confirmer-quitter'),
            onPressed: () => Navigator.pop(contexte, true),
            child: Text(proposee ? 'Refuser' : 'Quitter'),
          ),
        ],
      ),
    );
    if (confirme != true || !mounted) return;
    await _executer(
      demande,
      () => ref.read(attenteRepositoryProvider).quitter(demande.evenement.id),
      proposee ? 'Place refusée.' : 'Vous avez quitté la liste d\'attente.',
    );
  }

  Future<void> _confirmer(DemandeAttenteParticipant demande) => _executer(
        demande,
        () => ref.read(attenteRepositoryProvider).confirmer(demande.evenement.id),
        'Réservation confirmée pour « ${demande.evenement.titre} ».',
        reservation: true,
      );

  @override
  Widget build(BuildContext context) {
    final demandes = ref.watch(mesDemandesAttenteProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma liste d\'attente'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(mesDemandesAttenteProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: demandes.when(
        skipLoadingOnReload: true,
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesDemandesAttenteProvider),
        ),
        data: (liste) {
          if (liste.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(mesDemandesAttenteProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  EmptyView(
                    icone: Icons.hourglass_empty,
                    message: 'Vous n\'êtes sur aucune liste d\'attente.\nQuand un événement est complet, '
                        'vous pouvez rejoindre sa liste depuis sa fiche.',
                  ),
                ],
              ),
            );
          }
          final actives = liste.where((d) => d.estActive).toList();
          final historique = liste.where((d) => !d.estActive).toList();
          return RefreshIndicator(
            onRefresh: () => ref.refresh(mesDemandesAttenteProvider.future),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                for (final d in actives)
                  _CarteDemande(
                    demande: d,
                    occupee: _actionEnCoursId != null,
                    enCours: _actionEnCoursId == d.id,
                    onConfirmer: () => _confirmer(d),
                    onQuitter: () => _quitter(d),
                    onVoirBillets: () => context.go('/billets'),
                  ),
                if (historique.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text('Historique', style: Theme.of(context).textTheme.titleSmall),
                  ),
                  for (final d in historique)
                    _CarteDemande(
                      demande: d,
                      occupee: true,
                      enCours: false,
                      onConfirmer: () {},
                      onQuitter: () {},
                      onVoirBillets: () => context.go('/billets'),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CarteDemande extends StatelessWidget {
  const _CarteDemande({
    required this.demande,
    required this.occupee,
    required this.enCours,
    required this.onConfirmer,
    required this.onQuitter,
    required this.onVoirBillets,
  });

  final DemandeAttenteParticipant demande;
  final bool occupee;
  final bool enCours;
  final VoidCallback onConfirmer;
  final VoidCallback onQuitter;
  final VoidCallback onVoirBillets;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final info = statutAttenteInfo(demande.statut, c);
    final ev = demande.evenement;
    final limite = demande.dateLimiteConfirmation;

    return Card(
      key: Key('demande-${demande.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(ev.titre, style: Theme.of(context).textTheme.titleMedium)),
                const SizedBox(width: 8),
                Chip(
                  avatar: Icon(info.icone, size: 16, color: info.couleur),
                  label: Text(info.libelle, style: TextStyle(color: info.couleur, fontWeight: FontWeight.w600)),
                  visualDensity: VisualDensity.compact,
                  side: BorderSide.none,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(formatDateHeure(ev.dateDebut), style: TextStyle(color: c.onSurfaceVariant)),
            if (ev.ville != null && ev.ville!.isNotEmpty)
              Text(ev.ville!, style: TextStyle(color: c.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 8),
            Text('${demande.nombrePlaces} place(s) demandée(s) · inscrit le ${formatDateCourte(demande.dateInscription)}'),
            const SizedBox(height: 12),
            if (demande.estEnAttente) ...[
              Row(
                children: [
                  Icon(Icons.format_list_numbered, color: c.primary),
                  const SizedBox(width: 8),
                  Text('Position ${demande.rang} dans la file',
                      key: const Key('position-attente'), style: const TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
              const SizedBox(height: 4),
              Text('Vous serez prévenu(e) dès qu\'une place se libère.', style: TextStyle(color: c.onSurfaceVariant)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: Key('quitter-${demande.id}'),
                onPressed: occupee ? null : onQuitter,
                icon: const Icon(Icons.logout),
                label: const Text('Quitter la liste'),
              ),
            ],
            if (demande.estProposee) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  limite == null
                      ? 'Une place est réservée pour vous. Confirmez-la rapidement.'
                      : 'Une place est réservée pour vous. Confirmez avant ${formatDateHeure(limite)} '
                          '(${formatTempsRestant(limite.difference(DateTime.now()))}), sinon elle sera proposée au suivant.',
                  key: const Key('proposition-attente'),
                  style: TextStyle(color: c.onPrimaryContainer),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: Key('confirmer-${demande.id}'),
                      onPressed: occupee ? null : onConfirmer,
                      icon: enCours
                          ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.check),
                      label: Text(enCours ? 'Confirmation…' : 'Confirmer ma place'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: Key('refuser-${demande.id}'),
                    onPressed: occupee ? null : onQuitter,
                    child: const Text('Refuser'),
                  ),
                ],
              ),
            ],
            if (demande.statut == attenteConfirmee) ...[
              Text('Votre réservation est confirmée, vos billets sont disponibles.', style: TextStyle(color: info.couleur)),
              TextButton.icon(onPressed: onVoirBillets, icon: const Icon(Icons.confirmation_number_outlined), label: const Text('Voir mes billets')),
            ],
            if (demande.statut == attenteExpiree)
              Text('Le délai de confirmation est dépassé : la place a été proposée au participant suivant.',
                  style: TextStyle(color: c.onSurfaceVariant)),
            if (demande.statut == attenteAnnulee)
              Text('Demande annulée.', style: TextStyle(color: c.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}
