import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../shared/widgets.dart';
import '../../auth/domain/utilisateur.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/evenement.dart';
import 'evenements_providers.dart';
import 'widgets/evenement_card.dart';

class ModerationEvenementsScreen extends ConsumerStatefulWidget {
  const ModerationEvenementsScreen({super.key});

  @override
  ConsumerState<ModerationEvenementsScreen> createState() => _ModerationEvenementsScreenState();
}

class _ModerationEvenementsScreenState extends ConsumerState<ModerationEvenementsScreen> {
  String? _enCoursId;

  Future<void> _moderer(Evenement evenement, String nouveauStatut) async {
    final approuver = nouveauStatut == 'APPROUVE';
    final confirme = await showDialog<bool>(
      context: context,
      builder: (contexte) => AlertDialog(
        title: Text(approuver ? 'Approuver l\'événement ?' : 'Masquer l\'événement ?'),
        content: Text(
          approuver
              ? '« ${evenement.titre} » deviendra visible dans la liste publique et ouvert aux réservations.'
              : '« ${evenement.titre} » sera masqué et ne sera pas visible par les participants.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(contexte, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(contexte, true),
            child: Text(approuver ? 'Approuver' : 'Masquer'),
          ),
        ],
      ),
    );

    if (confirme != true || !mounted) return;

    setState(() => _enCoursId = evenement.id);
    try {
      await ref.read(evenementRepositoryProvider).moderer(evenement.id, nouveauStatut);
      ref.invalidate(evenementsAModererProvider);
      if (approuver) {
        ref.read(evenementsListeProvider.notifier).charger();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approuver
                ? '« ${evenement.titre} » a été approuvé.'
                : '« ${evenement.titre} » a été masqué.',
          ),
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
      if (mounted) setState(() => _enCoursId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).utilisateur?.role;
    if (role != RoleUtilisateur.administrateur) {
      return Scaffold(
        appBar: AppBar(title: const Text('Modération')),
        body: const EmptyView(
          icone: Icons.lock_outline,
          message: 'Cette section est réservée aux administrateurs.',
        ),
      );
    }

    final liste = ref.watch(evenementsAModererProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Modération des événements'),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(evenementsAModererProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: liste.when(
        loading: () => const LoadingView(),
        error: (erreur, _) => ErrorView(
          message: erreur is AppException ? erreur.message : 'Une erreur inattendue est survenue.',
          onRetry: () => ref.invalidate(evenementsAModererProvider),
        ),
        data: (evenements) {
          if (evenements.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(evenementsAModererProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  EmptyView(
                    icone: Icons.verified_outlined,
                    message: 'Aucun événement en attente de modération.',
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(evenementsAModererProvider.future),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: evenements.length,
              itemBuilder: (context, index) {
                final evenement = evenements[index];
                final enTraitement = _enCoursId == evenement.id;
                return EvenementCard(
                  evenement: evenement,
                  afficherStatut: true,
                  onTap: () => context.push('/evenements/${evenement.id}'),
                  footer: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _enCoursId != null ? null : () => _moderer(evenement, 'MASQUE'),
                          icon: const Icon(Icons.visibility_off_outlined),
                          label: const Text('Masquer'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed:
                              _enCoursId != null ? null : () => _moderer(evenement, 'APPROUVE'),
                          icon: enTraitement
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: const Text('Approuver'),
                        ),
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
