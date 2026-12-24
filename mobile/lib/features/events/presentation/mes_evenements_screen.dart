import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/evenement.dart';
import 'providers/evenement_gestion_providers.dart';
import 'evenements_providers.dart';
import 'widgets/evenement_card.dart';

class MesEvenementsScreen extends ConsumerWidget {
  const MesEvenementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.organisateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mes événements')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux organisateurs.',
        ),
      );
    }

    final liste = ref.watch(mesEvenementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes événements'),
        actions: [
          IconButton(
            tooltip: 'Rapports PDF',
            onPressed: () => context.push('/rapports'),
            icon: const Icon(Icons.summarize_outlined),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(mesEvenementsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'mes_evenements_fab',
        onPressed: () => context.push('/evenements/creer'),
        icon: const Icon(Icons.add),
        label: const Text('Créer'),
      ),
      body: liste.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(mesEvenementsProvider),
        ),
        data: (evenements) {
          if (evenements.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(mesEvenementsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  EmptyView(
                    icone: Icons.event_note_outlined,
                    message: 'Vous n\'avez pas encore créé d\'événement.',
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(mesEvenementsProvider.future),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: evenements.length,
              itemBuilder: (context, index) {
                final evenement = evenements[index];
                return EvenementCard(
                  evenement: evenement,
                  afficherStatut: true,

                  // Ouvrir les détails de l'événement
                  onTap: () => context.push('/evenements/${evenement.id}'),

                  // Bouton de scan des billets
                  footer: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            context.push(
                              '/scanner/${evenement.id}',
                              extra: evenement.titre,
                            );
                          },
                          icon: const Icon(Icons.qr_code_scanner),
                          label: const Text('Scanner les billets'),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        children: [
                          TextButton.icon(
                            key: Key('tableau-de-bord-${evenement.id}'),
                            onPressed: () => context.push(
                              '/evenements/${evenement.id}/tableau-de-bord',
                              extra: evenement.titre,
                            ),
                            icon: const Icon(Icons.insights_outlined),
                            label: const Text('Tableau de bord'),
                          ),
                          TextButton.icon(
                            key: Key('participants-${evenement.id}'),
                            onPressed: () => context.push(
                              '/evenements/${evenement.id}/participants',
                              extra: evenement.titre,
                            ),
                            icon: const Icon(Icons.groups_outlined),
                            label: const Text('Participants'),
                          ),
                          TextButton.icon(
                            key: Key('liste-attente-${evenement.id}'),
                            onPressed: () => context.push(
                              '/evenements/${evenement.id}/liste-attente',
                              extra: evenement.titre,
                            ),
                            icon: const Icon(Icons.hourglass_top_outlined),
                            label: const Text('Liste d\'attente'),
                          ),
                        ],
                      ),
                      if (evenement.statut != 'ANNULE' && evenement.statut != 'TERMINE')
                        Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                key: Key('modifier-${evenement.id}'),
                                onPressed: () => context.push(
                                  '/evenements/${evenement.id}/modifier',
                                  extra: evenement,
                                ),
                                icon: const Icon(Icons.edit_outlined),
                                label: const Text('Modifier'),
                              ),
                            ),
                            Expanded(
                              child: TextButton.icon(
                                key: Key('supprimer-${evenement.id}'),
                                onPressed: () => supprimerOuAnnulerEvenement(context, ref, evenement),
                                style: TextButton.styleFrom(
                                  foregroundColor: Theme.of(context).colorScheme.error,
                                ),
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Supprimer'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Suppression securisee : un evenement avec reservations n'est jamais efface (les billets et reservations
/// ne disparaissent pas silencieusement) ; on propose son annulation, qui prévient les participants.
Future<void> supprimerOuAnnulerEvenement(BuildContext context, WidgetRef ref, Evenement evenement) async {
  final repo = ref.read(evenementGestionRepositoryProvider);
  final reserve = evenement.placesDisponibles < evenement.capacite;
  if (reserve) {
    await _proposerAnnulation(context, ref, evenement);
    return;
  }

  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexte) => AlertDialog(
      title: const Text('Supprimer l\'événement ?'),
      content: Text('« ${evenement.titre} » sera supprimé définitivement.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(contexte, false), child: const Text('Conserver')),
        FilledButton(onPressed: () => Navigator.pop(contexte, true), child: const Text('Supprimer')),
      ],
    ),
  );
  if (confirme != true || !context.mounted) return;

  try {
    await repo.supprimer(evenement.id);
    _actualiser(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('« ${evenement.titre} » a été supprimé.')),
    );
  } on AppException catch (e) {
    if (!context.mounted) return;
    if (e.type == ErreurType.invalide) {
      // le serveur signale des reservations existantes : on bascule vers l'annulation
      await _proposerAnnulation(context, ref, evenement);
    } else {
      _erreur(context, e.message);
    }
  } catch (_) {
    if (context.mounted) _erreur(context, 'Une erreur inattendue est survenue.');
  }
}

Future<void> _proposerAnnulation(BuildContext context, WidgetRef ref, Evenement evenement) async {
  final confirme = await showDialog<bool>(
    context: context,
    builder: (contexte) => AlertDialog(
      title: const Text('Suppression impossible'),
      content: Text(
        '« ${evenement.titre} » a des réservations : il ne peut pas être supprimé, '
        'car les billets et réservations ne sont jamais effacés.\n\n'
        'Vous pouvez l\'annuler : les réservations seront annulées et les participants prévenus.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(contexte, false), child: const Text('Conserver')),
        FilledButton(
          onPressed: () => Navigator.pop(contexte, true),
          child: const Text('Annuler l\'événement'),
        ),
      ],
    ),
  );
  if (confirme != true || !context.mounted) return;

  try {
    await ref.read(evenementGestionRepositoryProvider).annuler(evenement.id);
    _actualiser(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('« ${evenement.titre} » a été annulé.')),
    );
  } on AppException catch (e) {
    if (context.mounted) _erreur(context, e.message);
  } catch (_) {
    if (context.mounted) _erreur(context, 'Une erreur inattendue est survenue.');
  }
}

void _actualiser(WidgetRef ref) {
  ref.invalidate(mesEvenementsProvider);
  ref.read(evenementsListeProvider.notifier).charger();
}

void _erreur(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(backgroundColor: Theme.of(context).colorScheme.error, content: Text(message)),
  );
}
