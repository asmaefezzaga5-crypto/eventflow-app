import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formats.dart';
import '../../../../shared/widgets.dart';
import '../../../auth/domain/utilisateur.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../tickets/domain/entities/billet_statut.dart';
import '../../domain/entities/suivi.dart';
import '../controllers/participants_controller.dart';
import '../providers/suivi_providers.dart';

/// Route /evenements/:id/participants : reservee au role ORGANISATEUR (le serveur verifie la propriete).
class ParticipantsScreen extends ConsumerWidget {
  const ParticipantsScreen({super.key, required this.evenementId, this.titreEvenement});

  final String evenementId;
  final String? titreEvenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Participants')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux organisateurs.',
        ),
      );
    }
    return ParticipantsView(evenementId: evenementId, titreEvenement: titreEvenement);
  }
}

class ParticipantsView extends ConsumerStatefulWidget {
  const ParticipantsView({
    super.key,
    required this.evenementId,
    this.titreEvenement,
    this.delaiRecherche = const Duration(milliseconds: 400),
  });

  final String evenementId;
  final String? titreEvenement;
  final Duration delaiRecherche;

  @override
  ConsumerState<ParticipantsView> createState() => _ParticipantsViewState();
}

class _ParticipantsViewState extends ConsumerState<ParticipantsView> {
  final _recherche = TextEditingController();
  Timer? _delai;

  @override
  void dispose() {
    _delai?.cancel();
    _recherche.dispose();
    super.dispose();
  }

  void _surSaisie(String texte) {
    _delai?.cancel();
    _delai = Timer(widget.delaiRecherche, () {
      if (mounted) ref.read(participantsControllerProvider(widget.evenementId).notifier).rechercher(texte);
    });
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.evenementId;
    final etat = ref.watch(participantsControllerProvider(id));
    final controleur = ref.read(participantsControllerProvider(id).notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Participants')),
      body: Column(
        children: [
          if (widget.titreEvenement != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Text(widget.titreEvenement!, style: Theme.of(context).textTheme.titleSmall),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              key: const Key('recherche-participants'),
              controller: _recherche,
              onChanged: _surSaisie,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Rechercher un participant',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (valeur, libelle) in const [(null, 'Toutes'), ('CONFIRMEE', 'Confirmées'), ('ANNULEE', 'Annulées')])
                  ChoiceChip(
                    key: Key('filtre-${valeur ?? 'toutes'}'),
                    label: Text(libelle),
                    selected: etat.statut == valeur,
                    onSelected: (_) => controleur.filtrer(valeur),
                  ),
              ],
            ),
          ),
          if (!etat.chargement && etat.erreur == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('${etat.totalElements} réservation(s)',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            ),
          Expanded(child: _corps(context, etat, controleur)),
        ],
      ),
    );
  }

  Widget _corps(BuildContext context, ParticipantsEtat etat, ParticipantsController controleur) {
    if (etat.chargement && etat.items.isEmpty) return const LoadingView();
    if (etat.erreur != null && etat.items.isEmpty) {
      return ErrorView(message: etat.erreur!, onRetry: controleur.charger);
    }
    if (etat.items.isEmpty) {
      return const EmptyView(icone: Icons.groups_outlined, message: 'Aucune réservation ne correspond.');
    }
    return RefreshIndicator(
      onRefresh: controleur.charger,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: etat.items.length + (etat.peutChargerPlus || etat.chargementPlus ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == etat.items.length) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: etat.chargementPlus
                    ? const CircularProgressIndicator()
                    : TextButton(
                        key: const Key('charger-plus'),
                        onPressed: controleur.chargerPlus,
                        child: const Text('Charger plus'),
                      ),
              ),
            );
          }
          final r = etat.items[index];
          return _Tuile(reservation: r, onTap: () => _afficherDetail(context, r));
        },
      ),
    );
  }

  void _afficherDetail(BuildContext context, ReservationParticipant r) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (contexte) => _Detail(reservation: r),
    );
  }
}

class _Tuile extends StatelessWidget {
  const _Tuile({required this.reservation, required this.onTap});

  final ReservationParticipant reservation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final r = reservation;
    final presents = r.billets.where((b) => b.statut == 'UTILISE').length;
    return ListTile(
      key: Key('reservation-${r.reservationId}'),
      onTap: onTap,
      title: Text(r.participantNom),
      subtitle: Text(
        '${r.nombrePlaces} place(s) · réservé le ${formatDateCourte(r.dateReservation)}'
        '${r.estConfirmee ? ' · $presents/${r.billets.length} entrée(s)' : ''}',
      ),
      trailing: Chip(
        label: Text(r.estConfirmee ? 'Confirmée' : 'Annulée'),
        backgroundColor: r.estConfirmee ? c.primaryContainer : c.errorContainer,
        side: BorderSide.none,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.reservation});

  final ReservationParticipant reservation;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final r = reservation;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.participantNom, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text('Réservation ${r.estConfirmee ? 'confirmée' : 'annulée'} · ${r.nombrePlaces} place(s)'),
            Text('Réservée le ${formatDateHeure(r.dateReservation)}', style: TextStyle(color: c.onSurfaceVariant)),
            const Divider(height: 24),
            Text('Billets', style: Theme.of(context).textTheme.titleSmall),
            for (final b in r.billets)
              Builder(builder: (context) {
                final info = statutBilletInfo(b.statut, c);
                return ListTile(
                  key: Key('billet-${b.id}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(info.icone, color: info.couleur),
                  title: Text(b.siege != null ? 'Siège ${b.siege}' : 'Billet #${b.id}'),
                  subtitle: b.dateValidation == null ? null : Text('Scanné le ${formatDateHeure(b.dateValidation!)}'),
                  trailing: Text(info.libelle, style: TextStyle(color: info.couleur, fontWeight: FontWeight.w600)),
                );
              }),
          ],
        ),
      ),
    );
  }
}
