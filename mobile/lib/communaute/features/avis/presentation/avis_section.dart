import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui.dart';
import '../../evenements/data/evenements_repository.dart';
import '../../evenements/domain/evenement.dart';
import '../domain/avis.dart';
import 'avis_providers.dart';

/// Rangée d'étoiles (note de 0 à 5, demi-étoile possible).
class Etoiles extends StatelessWidget {
  const Etoiles(this.note, {super.key, this.taille = 18});

  final double note;
  final double taille;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            note >= i
                ? Icons.star_rounded
                : (note >= i - 0.5
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded),
            size: taille,
            color: const Color(0xFFF59E0B),
          ),
      ],
    );
  }
}

/// Section « Avis » de la page détail : moyenne, liste et bouton pour noter.
class AvisSection extends ConsumerWidget {
  const AvisSection({super.key, required this.evenementId});

  final String evenementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final avis = ref.watch(avisProvider(evenementId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Avis',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _donnerAvis(context, ref),
              icon: const Icon(Icons.rate_review_outlined, size: 18),
              label: const Text('Donner mon avis'),
            ),
          ],
        ),
        avis.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text(e.toString()),
          data: (r) => r.nbAvis == 0
              ? Text('Aucun avis pour le moment.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Text((r.noteMoyenne ?? 0).toStringAsFixed(1),
                          style: theme.textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(width: 10),
                      Etoiles(r.noteMoyenne ?? 0, taille: 22),
                      const SizedBox(width: 10),
                      Text('(${r.nbAvis})', style: theme.textTheme.bodySmall),
                    ]),
                    const SizedBox(height: 8),
                    for (final a in r.avis.take(5)) _CarteAvis(a),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _donnerAvis(BuildContext context, WidgetRef ref) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FormulaireAvis(evenementId: evenementId),
    );
    if (ok == true) ref.invalidate(avisProvider(evenementId));
  }
}

class _CarteAvis extends StatelessWidget {
  const _CarteAvis(this.a);

  final Avis a;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: theme.colorScheme.primary,
                  child: Text(
                    a.auteurNom.isEmpty ? '?' : a.auteurNom[0].toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(a.auteurNom,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                Etoiles(a.note.toDouble(), taille: 16),
              ]),
              if (a.commentaire != null && a.commentaire!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(a.commentaire!),
              ],
              const SizedBox(height: 6),
              Text(formaterDate(a.dateCreation),
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormulaireAvis extends ConsumerStatefulWidget {
  const _FormulaireAvis({required this.evenementId});

  final String evenementId;

  @override
  ConsumerState<_FormulaireAvis> createState() => _FormulaireAvisState();
}

class _FormulaireAvisState extends ConsumerState<_FormulaireAvis> {
  final _commentaire = TextEditingController();
  int _note = 0;
  bool _envoi = false;
  String? _erreur;

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  Future<void> _publier() async {
    if (_note == 0) {
      setState(() => _erreur = 'Choisis une note de 1 à 5 étoiles.');
      return;
    }
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      await ref
          .read(avisRepositoryProvider)
          .laisser(widget.evenementId, _note, _commentaire.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _erreur = e.message);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 4, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Votre avis',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 38,
                  onPressed: () => setState(() => _note = i),
                  icon: Icon(
                    i <= _note
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: const Color(0xFFF59E0B),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _commentaire,
            maxLines: 3,
            maxLength: 1000,
            decoration: const InputDecoration(
                hintText: 'Racontez votre expérience (facultatif)'),
          ),
          if (_erreur != null) ...[
            const SizedBox(height: 8),
            BandeauErreur(_erreur!),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _envoi ? null : _publier,
            child: _envoi
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.5, color: Colors.white))
                : const Text('Publier'),
          ),
        ],
      ),
    );
  }
}
