import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors.dart';
import '../../../events/domain/evenement.dart';
import '../../domain/entities/attente.dart';
import '../providers/attente_providers.dart';

/// Bouton de la fiche evenement quand l'evenement est complet : rejoindre la liste d'attente, ou suivre sa demande.
class BoutonListeAttente extends ConsumerWidget {
  const BoutonListeAttente({super.key, required this.evenement});

  final Evenement evenement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final demande = ref.watch(demandeActivePourProvider(evenement.id));

    if (demande == null) {
      return FilledButton.icon(
        key: const Key('rejoindre-attente'),
        onPressed: () async {
          // Le bouton se transforme des que la demande est enregistree : on garde le messager avant d'attendre.
          final messager = ScaffoldMessenger.of(context);
          final rejointe = await ouvrirFeuilleAttente(context, evenement);
          if (rejointe != null) {
            messager.showSnackBar(
              SnackBar(content: Text('Vous êtes en position ${rejointe.rang} sur la liste d\'attente.')),
            );
          }
        },
        icon: const Icon(Icons.hourglass_top),
        label: const Text('Rejoindre la liste d\'attente'),
      );
    }

    return FilledButton.tonalIcon(
      key: const Key('voir-attente'),
      onPressed: () => context.push('/billets/attente'),
      icon: Icon(demande.estProposee ? Icons.notifications_active_outlined : Icons.hourglass_top),
      label: Text(
        demande.estProposee
            ? 'Une place vous est proposée : confirmer'
            : 'Sur la liste d\'attente · position ${demande.rang}',
      ),
    );
  }
}

/// Feuille de choix du nombre de places pour rejoindre la liste d'attente.
Future<DemandeAttenteParticipant?> ouvrirFeuilleAttente(BuildContext context, Evenement evenement) {
  return showModalBottomSheet<DemandeAttenteParticipant>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FeuilleAttente(evenement: evenement),
  );
}

class _FeuilleAttente extends ConsumerStatefulWidget {
  const _FeuilleAttente({required this.evenement});

  final Evenement evenement;

  @override
  ConsumerState<_FeuilleAttente> createState() => _FeuilleAttenteState();
}

class _FeuilleAttenteState extends ConsumerState<_FeuilleAttente> {
  static const int _max = 10;

  int _nombrePlaces = 1;
  bool _enCours = false;
  String? _erreur;

  Future<void> _rejoindre() async {
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final demande = await ref.read(attenteRepositoryProvider).rejoindre(widget.evenement.id, _nombrePlaces);
      ref.invalidate(mesDemandesAttenteProvider);
      if (mounted) Navigator.pop(context, demande);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Liste d\'attente', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(widget.evenement.titre, style: TextStyle(color: couleurs.onSurfaceVariant)),
          const SizedBox(height: 12),
          const Text(
            'Cet événement est complet. Dès qu\'une place se libère, elle vous est proposée selon votre ordre '
            'd\'inscription : vous aurez un délai limité pour la confirmer.',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(child: Text('Nombre de places')),
              IconButton.outlined(
                key: const Key('moins-places'),
                onPressed: _enCours || _nombrePlaces <= 1 ? null : () => setState(() => _nombrePlaces--),
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 48,
                child: Text('$_nombrePlaces',
                    key: const Key('nombre-places'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton.outlined(
                key: const Key('plus-places'),
                onPressed: _enCours || _nombrePlaces >= _max ? null : () => setState(() => _nombrePlaces++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          if (_erreur != null) ...[
            const SizedBox(height: 12),
            Text(_erreur!, key: const Key('erreur-attente'), style: TextStyle(color: couleurs.error)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('valider-attente'),
              onPressed: _enCours ? null : _rejoindre,
              icon: _enCours
                  ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.hourglass_top),
              label: Text(_enCours ? 'Inscription…' : 'Rejoindre la liste'),
            ),
          ),
        ],
      ),
    );
  }
}
