import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/complements.dart';
import '../../../core/errors.dart';
import '../../../core/formats.dart';
import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../attente/presentation/widgets/bouton_liste_attente.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../reservations/presentation/reservations_providers.dart';
import '../../reservations/presentation/reserver_sheet.dart';
import '../domain/evenement.dart';
import 'evenements_providers.dart';
import 'widgets/evenement_card.dart';

class EvenementDetailScreen extends ConsumerWidget {
  const EvenementDetailScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(evenementDetailProvider(id));
    final role = ref.watch(authProvider).utilisateur?.role;
    final estParticipant = role == RoleUtilisateur.participant;
    final dejaReserves =
        estParticipant ? ref.watch(reservationsConfirmeesIdsProvider) : const <String>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Détail de l\'événement')),
      body: detail.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(evenementDetailProvider(id)),
        ),
        data: (evenement) => _Contenu(
          evenement: evenement,
          estParticipant: estParticipant,
          dejaReserve: dejaReserves.contains(evenement.id),
        ),
      ),
    );
  }
}

class _Contenu extends StatelessWidget {
  const _Contenu({
    required this.evenement,
    required this.estParticipant,
    required this.dejaReserve,
  });

  final Evenement evenement;
  final bool estParticipant;
  final bool dejaReserve;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final texte = Theme.of(context).textTheme;
    final lieu = [evenement.adresse, evenement.ville].whereType<String>().where((s) => s.isNotEmpty).join(', ');

    return Column(
      children: [
        Expanded(
          child: ListView(
            children: [
              Container(
                height: 140,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [couleurs.primaryContainer, couleurs.tertiaryContainer],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Center(
                  child: Icon(iconeCategorie(evenement.categorie?.nom),
                      size: 72, color: couleurs.onPrimaryContainer.withAlpha(160)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (evenement.categorie != null)
                      Chip(label: Text(evenement.categorie!.nom), visualDensity: VisualDensity.compact),
                    const SizedBox(height: 8),
                    Text(evenement.titre, style: texte.headlineSmall),
                    const SizedBox(height: 16),
                    _Info(icone: Icons.schedule, titre: 'Date', valeur: formatPlage(evenement.dateDebut, evenement.dateFin)),
                    if (lieu.isNotEmpty) _Info(icone: Icons.place_outlined, titre: 'Lieu', valeur: lieu),
                    if (evenement.organisateurNom != null)
                      _Info(icone: Icons.campaign_outlined, titre: 'Organisateur', valeur: evenement.organisateurNom!),
                    _Info(
                      icone: Icons.people_outline,
                      titre: 'Places',
                      valeur: evenement.estComplet
                          ? 'Complet (${evenement.capacite} places)'
                          : '${evenement.placesDisponibles} disponibles sur ${evenement.capacite}',
                    ),
                    if (evenement.placesNumerotees)
                      const _Info(
                          icone: Icons.event_seat_outlined,
                          titre: 'Placement',
                          valeur: 'Places numérotées : vous choisirez votre siège'),
                    if (evenement.description != null && evenement.description!.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text('À propos', style: texte.titleMedium),
                      const SizedBox(height: 8),
                      Text(evenement.description!),
                    ],
                    const SizedBox(height: 16),
                    Consumer(
                      builder: (context, ref, _) =>
                          ref.watch(complementsEvenementProvider)(evenement.id),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (estParticipant)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: _boutonAction(context),
              ),
            ),
          ),
      ],
    );
  }

  Widget _boutonAction(BuildContext context) {
    if (dejaReserve) {
      return FilledButton.tonalIcon(
        onPressed: null,
        icon: const Icon(Icons.check_circle_outline),
        label: const Text('Déjà réservé'),
      );
    }
    if (evenement.statut != 'APPROUVE') {
      return FilledButton.tonalIcon(
        onPressed: null,
        icon: const Icon(Icons.hourglass_top),
        label: const Text('Événement non ouvert aux réservations'),
      );
    }
    if (!evenement.dateDebut.isAfter(DateTime.now())) {
      return FilledButton.tonalIcon(
        onPressed: null,
        icon: const Icon(Icons.event_busy),
        label: const Text('Réservations closes'),
      );
    }
    if (evenement.estComplet) {
      return BoutonListeAttente(evenement: evenement);
    }
    return FilledButton.icon(
      onPressed: () async {
        final creee = await ouvrirFeuilleReservation(context, evenement);
        if (creee != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Réservation confirmée (${creee.nombrePlaces} place(s)) pour « ${evenement.titre} ».',
              ),
            ),
          );
        }
      },
      icon: const Icon(Icons.confirmation_number_outlined),
      label: const Text('Réserver'),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icone, required this.titre, required this.valeur});

  final IconData icone;
  final String titre;
  final String valeur;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: couleurs.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titre, style: TextStyle(color: couleurs.onSurfaceVariant, fontSize: 12)),
                Text(valeur),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
