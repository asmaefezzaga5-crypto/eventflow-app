import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/attente/presentation/widgets/bouton_liste_attente.dart';
import '../features/auth/domain/utilisateur.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/events/presentation/evenements_providers.dart';
import '../features/reservations/presentation/reservations_providers.dart';
import '../features/reservations/presentation/reserver_sheet.dart';

/// Barre du bas de la page de détail : places restantes + Réserver / Liste d'attente.
/// Utilise la réservation et la liste d'attente développées par la binôme.
/// Visible uniquement pour un participant.
class BarreReservation extends ConsumerWidget {
  const BarreReservation({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.participant) return const SizedBox.shrink();

    final detail = ref.watch(evenementDetailProvider(id));
    final dejaReserve = ref.watch(reservationsConfirmeesIdsProvider).contains(id);
    final theme = Theme.of(context);

    return detail.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (evenement) {
        Widget bouton;
        if (dejaReserve) {
          bouton = const FilledButton.tonal(
            onPressed: null,
            child: Text('Déjà réservé'),
          );
        } else if (evenement.statut != 'APPROUVE') {
          bouton = const FilledButton.tonal(
            onPressed: null,
            child: Text('Non ouvert aux réservations'),
          );
        } else if (!evenement.dateDebut.isAfter(DateTime.now())) {
          bouton = const FilledButton.tonal(
            onPressed: null,
            child: Text('Réservations closes'),
          );
        } else if (evenement.estComplet) {
          bouton = BoutonListeAttente(evenement: evenement);
        } else {
          bouton = FilledButton.icon(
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
                      Text('${evenement.placesDisponibles}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary)),
                    ],
                  ),
                  const SizedBox(width: 20),
                  Expanded(child: bouton),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
